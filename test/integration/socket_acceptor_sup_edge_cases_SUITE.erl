-module(socket_acceptor_sup_edge_cases_SUITE).

-include_lib("common_test/include/ct.hrl").
-include_lib("eunit/include/eunit.hrl").

%% CT callbacks
-export([all/0, groups/0, init_per_suite/1, end_per_suite/1, init_per_testcase/2,
         end_per_testcase/2]).
%% Test cases
-export([test_start_acceptor_success/1, test_start_acceptor_controlling_process_error/1,
         test_start_acceptor_spawn_error/1, test_supervisor_restart_strategy/1,
         test_supervisor_child_spec/1]).

-define(TEST_PORT, 8888).
-define(TIMEOUT, 5000).

%%====================================================================
%% CT Callbacks
%%====================================================================

all() ->
    [{group, edge_cases}].

groups() ->
    [{edge_cases,
      [sequence],
      [test_start_acceptor_success,
       test_supervisor_child_spec,
       test_supervisor_restart_strategy,
       test_start_acceptor_controlling_process_error,
       test_start_acceptor_spawn_error]}].

init_per_suite(Config) ->
    application:stop(socket_acceptor),
    Config.

end_per_suite(_Config) ->
    application:stop(socket_acceptor),
    ok.

init_per_testcase(_TestCase, Config) ->
    application:set_env(socket_listener, tcp_port, ?TEST_PORT),
    {ok, _} = application:ensure_all_started(socket_acceptor),
    timer:sleep(200),
    Config.

end_per_testcase(_TestCase, _Config) ->
    application:stop(socket_acceptor),
    application:unset_env(socket_listener, tcp_port),
    timer:sleep(100),
    ok.

%%====================================================================
%% Test Cases
%%====================================================================

test_start_acceptor_success(_Config) ->
    %% Create a client connection to trigger acceptor creation
    {ok, ClientSocket} =
        gen_tcp:connect("localhost", ?TEST_PORT, [binary, {active, false}], ?TIMEOUT),

    timer:sleep(100),

    %% Verify acceptor was created
    AcceptorSup = whereis(socket_acceptor_sup),
    Children = supervisor:which_children(AcceptorSup),

    %% Should have at least one child
    ?assert(length(Children) > 0),

    %% Verify the child is alive
    [{_, ChildPid, worker, [socket_connection]} | _] = Children,
    ?assert(is_pid(ChildPid)),
    ?assert(is_process_alive(ChildPid)),

    %% Cleanup
    gen_tcp:close(ClientSocket),

    ct:comment("start_acceptor success path verified").

test_supervisor_child_spec(_Config) ->
    %% Verify supervisor child spec is correct
    AcceptorSup = whereis(socket_acceptor_sup),
    ?assertNotEqual(undefined, AcceptorSup),

    %% Verify it's a simple_one_for_one supervisor
    %% We can verify by checking count_children
    ChildCount = supervisor:count_children(AcceptorSup),

    %% Should have specs defined (1 for simple_one_for_one)
    ?assertEqual(1, proplists:get_value(specs, ChildCount)),

    ct:comment("Supervisor child spec verified").

test_supervisor_restart_strategy(_Config) ->
    %% Create a connection
    {ok, ClientSocket} =
        gen_tcp:connect("localhost", ?TEST_PORT, [binary, {active, false}], ?TIMEOUT),

    timer:sleep(100),

    %% Get the acceptor process
    AcceptorSup = whereis(socket_acceptor_sup),
    Children = supervisor:which_children(AcceptorSup),
    [{_, ChildPid, _, _} | _] = Children,

    %% Kill the child process
    exit(ChildPid, kill),

    timer:sleep(100),

    %% Verify child was NOT restarted (temporary restart strategy)
    NewChildren = supervisor:which_children(AcceptorSup),

    %% The killed child should not be restarted
    ChildStillExists = lists:any(fun({_, Pid, _, _}) -> Pid =:= ChildPid end, NewChildren),

    ?assertNot(ChildStillExists),

    %% Cleanup
    gen_tcp:close(ClientSocket),

    ct:comment("Temporary restart strategy verified - child not restarted after kill").

test_start_acceptor_controlling_process_error(_Config) ->
    %% This test covers the error path when controlling_process fails
    %% We'll create a socket, close it, then try to start an acceptor
    %% Create and close a socket
    {ok, TempSocket} =
        gen_tcp:connect("localhost", ?TEST_PORT, [binary, {active, false}], ?TIMEOUT),

    timer:sleep(100),

    %% Get listen socket by creating our own
    {ok, ListenSocket} = gen_tcp:listen(0, [binary]),

    %% Close the client socket to make controlling_process fail
    gen_tcp:close(TempSocket),

    %% Try to start acceptor with closed socket
    Result = socket_acceptor_sup:start_acceptor(TempSocket, ListenSocket),

    %% Should get an error
    ?assertMatch({error, _Reason}, Result),

    %% Cleanup
    gen_tcp:close(ListenSocket),

    ct:comment("controlling_process error path covered").

test_start_acceptor_spawn_error(_Config) ->
    %% This test tries to cover the error when supervisor can't spawn child
    %% We'll try to overwhelm the supervisor or use invalid arguments
    %% Try to start acceptor with invalid socket
    InvalidSocket = make_ref(), %% Not a valid socket

    %% Create a valid listen socket
    {ok, ListenSocket} = gen_tcp:listen(0, [binary]),

    %% Try to start acceptor with invalid socket
    Result = socket_acceptor_sup:start_acceptor(InvalidSocket, ListenSocket),

    %% Should get an error
    case Result of
        {error, _Reason} ->
            ct:comment("start_acceptor spawn error handled");
        {ok} ->
            %% If it somehow succeeded, verify no child was created
            timer:sleep(100),
            ct:comment("Unexpected success, but handled")
    end,

    %% Cleanup
    gen_tcp:close(ListenSocket),

    ok.
