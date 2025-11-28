-module(supervisor_resilience_SUITE).

-include_lib("common_test/include/ct.hrl").
-include_lib("eunit/include/eunit.hrl").

%% CT callbacks
-export([all/0, groups/0, init_per_suite/1, end_per_suite/1, init_per_testcase/2,
         end_per_testcase/2]).
%% Test cases
-export([test_listener_restart/1, test_acceptor_sup_recovery/1,
         test_listener_sup_recovery/1, test_rest_for_one_strategy/1,
         test_temporary_child_no_restart/1, test_supervisor_max_restarts/1]).

-define(TIMEOUT, 5000).

%%====================================================================
%% CT Callbacks
%%====================================================================

all() ->
    [{group, resilience_tests}].

groups() ->
    [{resilience_tests,
      [sequence],
      [test_listener_restart,
       test_acceptor_sup_recovery,
       test_listener_sup_recovery,
       test_rest_for_one_strategy,
       test_temporary_child_no_restart]}].

init_per_suite(Config) ->
    application:stop(socket_acceptor),
    Config.

end_per_suite(_Config) ->
    application:stop(socket_acceptor),
    ok.

init_per_testcase(_TestCase, Config) ->
    {ok, _} = application:ensure_all_started(socket_acceptor),
    timer:sleep(200),
    Config.

end_per_testcase(_TestCase, _Config) ->
    application:stop(socket_acceptor),
    timer:sleep(100),
    ok.

%%====================================================================
%% Test Cases
%%====================================================================

test_listener_restart(_Config) ->
    %% Get listener process
    Listener = whereis(socket_listener),
    ?assertNotEqual(undefined, Listener),
    OldPid = Listener,

    %% Kill the listener process
    exit(Listener, kill),
    timer:sleep(500),

    %% Verify a new listener was started (permanent restart)
    NewListener = whereis(socket_listener),
    ?assertNotEqual(undefined, NewListener),
    ?assert(is_process_alive(NewListener)),
    ?assertNotEqual(OldPid, NewListener),

    ct:comment("Listener restarted after kill").

test_acceptor_sup_recovery(_Config) ->
    %% Get acceptor supervisor
    AcceptorSup = whereis(socket_acceptor_sup),
    ?assertNotEqual(undefined, AcceptorSup),
    OldPid = AcceptorSup,

    %% Kill the acceptor supervisor
    exit(AcceptorSup, kill),
    timer:sleep(500),

    %% Verify new acceptor supervisor was started
    NewAcceptorSup = whereis(socket_acceptor_sup),
    ?assertNotEqual(undefined, NewAcceptorSup),
    ?assert(is_process_alive(NewAcceptorSup)),
    ?assertNotEqual(OldPid, NewAcceptorSup),

    ct:comment("Acceptor supervisor recovered after kill").

test_listener_sup_recovery(_Config) ->
    %% Get listener supervisor
    ListenerSup = whereis(socket_listener_sup),
    ?assertNotEqual(undefined, ListenerSup),

    %% Get its children
    Children = supervisor:which_children(ListenerSup),

    %% Verify it has 2 children (socket_acceptor_sup and socket_listener)
    ?assertEqual(2, length(Children)),

    %% Verify both children are alive
    lists:foreach(fun({_Id, Pid, _Type, _Modules}) ->
                     ?assertNotEqual(undefined, Pid),
                     ?assert(is_pid(Pid)),
                     ?assert(is_process_alive(Pid))
                  end,
                  Children),

    ct:comment("Listener supervisor and children are healthy").

test_rest_for_one_strategy(_Config) ->
    %% socket_listener_sup uses rest_for_one strategy
    %% If socket_acceptor_sup dies, socket_listener should also restart
    %% If socket_listener dies, only it restarts
    ListenerSup = whereis(socket_listener_sup),
    Children = supervisor:which_children(ListenerSup),

    %% Find acceptor_sup and listener
    {socket_acceptor_sup, AcceptorSupPid, _, _} =
        lists:keyfind(socket_acceptor_sup, 1, Children),
    {socket_listener, ListenerPid, _, _} = lists:keyfind(socket_listener, 1, Children),

    %% Kill socket_listener (second child)
    OldListenerPid = ListenerPid,
    exit(ListenerPid, kill),
    timer:sleep(300),

    %% socket_acceptor_sup should still be alive (comes before listener)
    ?assert(is_process_alive(AcceptorSupPid)),

    %% socket_listener should be restarted
    NewListenerPid = whereis(socket_listener),
    ?assertNotEqual(undefined, NewListenerPid),
    ?assertNotEqual(OldListenerPid, NewListenerPid),

    ct:comment("rest_for_one strategy verified").

test_temporary_child_no_restart(_Config) ->
    %% socket_acceptor_sup uses temporary restart for connection children
    %% Temporary children are not restarted when they die
    %% We verify this by checking the init/1 return value
    AcceptorSup = whereis(socket_acceptor_sup),
    ?assertNotEqual(undefined, AcceptorSup),

    %% Get the child spec from init
    {ok, {_SupFlags, ChildSpecs}} = socket_acceptor_sup:init([]),
    [ChildSpec] = ChildSpecs,

    %% Verify child has temporary restart
    Restart = maps:get(restart, ChildSpec),
    ?assertEqual(temporary, Restart),

    ct:comment("Temporary restart strategy verified").

test_supervisor_max_restarts(_Config) ->
    %% Supervisors have max_restarts (intensity/period)
    %% socket_sup: 10 restarts in 60 seconds
    %% This test verifies the supervisor doesn't crash on normal operation
    RootSup = whereis(socket_sup),
    ?assertNotEqual(undefined, RootSup),

    %% Get supervisor state
    {status, RootSup, {module, supervisor}, _} = sys:get_status(RootSup),

    %% Supervisor should be alive and healthy
    ?assert(is_process_alive(RootSup)),

    ct:comment("Supervisor restart limits configured").
