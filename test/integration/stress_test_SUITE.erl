-module(stress_test_SUITE).

-include_lib("common_test/include/ct.hrl").
-include_lib("eunit/include/eunit.hrl").

%% CT callbacks
-export([all/0, groups/0, init_per_suite/1, end_per_suite/1, init_per_testcase/2,
         end_per_testcase/2]).
%% Test cases
-export([test_concurrent_connections/1, test_rapid_connect_disconnect/1,
         test_connection_burst/1, test_long_running_connections/1, test_supervisor_under_load/1]).

-define(TEST_PORT, 8586).
-define(TIMEOUT, 10000).

%%====================================================================
%% CT Callbacks
%%====================================================================

all() ->
    [{group, stress_tests}].

groups() ->
    [{stress_tests,
      [sequence],
      [test_concurrent_connections,
       test_rapid_connect_disconnect,
       test_connection_burst,
       test_long_running_connections,
       test_supervisor_under_load]}].

init_per_suite(Config) ->
    application:stop(socket_acceptor),
    %% Set test port (socket_listener reads from socket_listener env)
    application:set_env(socket_listener, tcp_port, ?TEST_PORT),
    Config.

end_per_suite(_Config) ->
    application:stop(socket_acceptor),
    application:unset_env(socket_listener, tcp_port),
    ok.

init_per_testcase(_TestCase, Config) ->
    {ok, _} = application:ensure_all_started(socket_acceptor),
    timer:sleep(200),
    Config.

end_per_testcase(_TestCase, _Config) ->
    application:stop(socket_acceptor),
    timer:sleep(200),
    ok.

%%====================================================================
%% Test Cases
%%====================================================================

test_concurrent_connections(_Config) ->
    %% Create many concurrent connections
    NumConnections = 50,

    %% Spawn clients concurrently
    Parent = self(),
    Pids =
        [spawn(fun() ->
                  Result =
                      gen_tcp:connect("localhost", ?TEST_PORT, [binary, {active, false}], ?TIMEOUT),
                  Parent ! {self(), Result}
               end)
         || _ <- lists:seq(1, NumConnections)],

    %% Collect results
    Results = collect_results(Pids, []),

    %% Count successful connections
    SuccessCount = length([ok || {ok, _} <- Results]),

    ct:log("Successful connections: ~p/~p", [SuccessCount, NumConnections]),

    %% We expect most connections to succeed
    ?assert(SuccessCount >= NumConnections * 0.8),

    %% Close all successful connections
    [gen_tcp:close(Socket) || {ok, Socket} <- Results],

    timer:sleep(100),

    ct:comment("Concurrent connections: ~p/~p succeeded", [SuccessCount, NumConnections]).

test_rapid_connect_disconnect(_Config) ->
    %% Rapidly connect and disconnect
    NumCycles = 30,

    Results =
        lists:map(fun(_) ->
                     case gen_tcp:connect("localhost", ?TEST_PORT, [binary, {active, false}], 2000)
                     of
                         {ok, Socket} ->
                             gen_tcp:close(Socket),
                             ok;
                         {error, Reason} ->
                             {error, Reason}
                     end
                  end,
                  lists:seq(1, NumCycles)),

    SuccessCount = length([ok || ok <- Results]),

    ct:log("Successful cycles: ~p/~p", [SuccessCount, NumCycles]),

    %% Most should succeed
    ?assert(SuccessCount >= NumCycles * 0.8),

    ct:comment("Rapid connect/disconnect: ~p/~p succeeded", [SuccessCount, NumCycles]).

test_connection_burst(_Config) ->
    %% Create a burst of connections in quick succession
    NumBursts = 3,
    ConnectionsPerBurst = 20,

    Results =
        lists:flatmap(fun(_BurstNum) ->
                         %% Create burst
                         Sockets =
                             lists:filtermap(fun(_) ->
                                                case gen_tcp:connect("localhost",
                                                                     ?TEST_PORT,
                                                                     [binary, {active, false}],
                                                                     1000)
                                                of
                                                    {ok, Socket} ->
                                                        {true, Socket};
                                                    {error, _} ->
                                                        false
                                                end
                                             end,
                                             lists:seq(1, ConnectionsPerBurst)),

                         %% Brief pause
                         timer:sleep(50),

                         %% Close all
                         [gen_tcp:close(S) || S <- Sockets],

                         timer:sleep(100),

                         Sockets
                      end,
                      lists:seq(1, NumBursts)),

    TotalExpected = NumBursts * ConnectionsPerBurst,
    TotalSucceeded = length(Results),

    ct:log("Total connections: ~p/~p", [TotalSucceeded, TotalExpected]),

    ?assert(TotalSucceeded >= TotalExpected * 0.7),

    ct:comment("Connection bursts: ~p/~p succeeded", [TotalSucceeded, TotalExpected]).

test_long_running_connections(_Config) ->
    %% Create connections and keep them open
    NumConnections = 10,
    Duration = 2000, %% milliseconds

    %% Connect all
    Sockets =
        lists:filtermap(fun(_) ->
                           case gen_tcp:connect("localhost",
                                                ?TEST_PORT,
                                                [binary, {active, false}],
                                                ?TIMEOUT)
                           of
                               {ok, Socket} ->
                                   {true, Socket};
                               {error, _} ->
                                   false
                           end
                        end,
                        lists:seq(1, NumConnections)),

    ct:log("Opened ~p long-running connections", [length(Sockets)]),

    %% Keep them open
    timer:sleep(Duration),

    %% Verify all are still alive
    AliveCount =
        length(lists:filter(fun(Socket) ->
                               case inet:sockname(Socket) of
                                   {ok, _} ->
                                       true;
                                   {error, _} ->
                                       false
                               end
                            end,
                            Sockets)),

    ct:log("Connections still alive: ~p/~p", [AliveCount, length(Sockets)]),

    %% Close all
    [gen_tcp:close(S) || S <- Sockets],

    ?assert(AliveCount >= length(Sockets) * 0.9),

    ct:comment("Long-running connections maintained: ~p/~p", [AliveCount, length(Sockets)]).

test_supervisor_under_load(_Config) ->
    %% Verify supervisors remain stable under load
    NumConnections = 30,

    %% Get initial supervisor PIDs
    RootSup = whereis(socket_sup),
    ListenerSup = whereis(socket_listener_sup),
    AcceptorSup = whereis(socket_acceptor_sup),
    Listener = whereis(socket_listener),

    ?assertNotEqual(undefined, RootSup),
    ?assertNotEqual(undefined, ListenerSup),
    ?assertNotEqual(undefined, AcceptorSup),
    ?assertNotEqual(undefined, Listener),

    %% Create load
    Sockets =
        lists:filtermap(fun(_) ->
                           case gen_tcp:connect("localhost",
                                                ?TEST_PORT,
                                                [binary, {active, false}],
                                                2000)
                           of
                               {ok, Socket} ->
                                   %% Send some data
                                   gen_tcp:send(Socket, <<"test">>),
                                   {true, Socket};
                               {error, _} ->
                                   false
                           end
                        end,
                        lists:seq(1, NumConnections)),

    timer:sleep(500),

    %% Verify supervisors are still the same (not restarted)
    ?assertEqual(RootSup, whereis(socket_sup)),
    ?assertEqual(ListenerSup, whereis(socket_listener_sup)),
    ?assertEqual(AcceptorSup, whereis(socket_acceptor_sup)),
    ?assertEqual(Listener, whereis(socket_listener)),

    %% Verify all are alive
    ?assert(is_process_alive(RootSup)),
    ?assert(is_process_alive(ListenerSup)),
    ?assert(is_process_alive(AcceptorSup)),
    ?assert(is_process_alive(Listener)),

    %% Cleanup
    [gen_tcp:close(S) || S <- Sockets],

    ct:comment("Supervisors remained stable under load").

%%====================================================================
%% Helper Functions
%%====================================================================

collect_results([], Acc) ->
    Acc;
collect_results([Pid | Rest], Acc) ->
    receive
        {Pid, Result} ->
            collect_results(Rest, [Result | Acc])
    after 5000 ->
        collect_results(Rest, [{error, timeout} | Acc])
    end.
