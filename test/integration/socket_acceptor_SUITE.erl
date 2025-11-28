-module(socket_acceptor_SUITE).

-include_lib("common_test/include/ct.hrl").
-include_lib("eunit/include/eunit.hrl").

-export([all/0, groups/0, init_per_suite/1, end_per_suite/1, init_per_testcase/2,
         end_per_testcase/2]).
-export([test_application_start/1, test_application_stop/1, test_supervisor_tree/1,
         test_socket_listener_sup_started/1, test_socket_acceptor_sup_started/1,
         test_socket_listener_started/1, test_supervisor_hierarchy/1, test_application_restart/1,
         test_supervisor_children_count/1]).

%%====================================================================
%% CT Callbacks
%%====================================================================

all() ->
    [{group, application_lifecycle}, {group, supervisor_tree}].

groups() ->
    [{application_lifecycle,
      [sequence],
      [test_application_start, test_application_stop, test_application_restart]},
     {supervisor_tree,
      [parallel],
      [test_supervisor_tree,
       test_socket_listener_sup_started,
       test_socket_acceptor_sup_started,
       test_socket_listener_started,
       test_supervisor_hierarchy,
       test_supervisor_children_count]}].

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
%% Test Cases - Application Lifecycle
%%====================================================================

test_application_start(_Config) ->
    Apps = application:which_applications(),
    ?assert(lists:keymember(socket_acceptor, 1, Apps)),

    ct:comment("Application started successfully").

test_application_stop(_Config) ->
    ok = application:stop(socket_acceptor),

    Apps = application:which_applications(),
    ?assertNot(lists:keymember(socket_acceptor, 1, Apps)),

    ct:comment("Application stopped successfully").

test_application_restart(_Config) ->
    ok = application:stop(socket_acceptor),
    timer:sleep(100),

    Apps1 = application:which_applications(),
    ?assertNot(lists:keymember(socket_acceptor, 1, Apps1)),

    {ok, _} = application:ensure_all_started(socket_acceptor),
    timer:sleep(100),

    Apps2 = application:which_applications(),
    ?assert(lists:keymember(socket_acceptor, 1, Apps2)),

    ct:comment("Application restarted successfully").

%%====================================================================
%% Test Cases - Supervisor Tree
%%====================================================================

test_supervisor_tree(_Config) ->
    RootSup = whereis(socket_sup),
    ?assertNotEqual(undefined, RootSup),
    ?assert(is_process_alive(RootSup)),

    ct:comment("Supervisor tree is properly established").

test_socket_listener_sup_started(_Config) ->
    ListenerSup = whereis(socket_listener_sup),
    ?assertNotEqual(undefined, ListenerSup),
    ?assert(is_process_alive(ListenerSup)),

    RegisteredNames = erlang:registered(),
    ?assert(lists:member(socket_listener_sup, RegisteredNames)),

    ct:comment("socket_listener_sup is running").

test_socket_acceptor_sup_started(_Config) ->
    AcceptorSup = whereis(socket_acceptor_sup),
    ?assertNotEqual(undefined, AcceptorSup),
    ?assert(is_process_alive(AcceptorSup)),

    RegisteredNames = erlang:registered(),
    ?assert(lists:member(socket_acceptor_sup, RegisteredNames)),

    ct:comment("socket_acceptor_sup is running").

test_socket_listener_started(_Config) ->
    Listener = whereis(socket_listener),
    ?assertNotEqual(undefined, Listener),
    ?assert(is_process_alive(Listener)),

    RegisteredNames = erlang:registered(),
    ?assert(lists:member(socket_listener, RegisteredNames)),

    ct:comment("socket_listener is running").

test_supervisor_hierarchy(_Config) ->
    RootSup = whereis(socket_sup),

    RootChildren = supervisor:which_children(RootSup),
    ?assertEqual(1, length(RootChildren)),

    [{socket_listener_sup, ListenerSupPid, supervisor, [socket_listener_sup]}] = RootChildren,
    ?assert(is_pid(ListenerSupPid)),
    ?assert(is_process_alive(ListenerSupPid)),

    ListenerSupChildren = supervisor:which_children(ListenerSupPid),
    ?assertEqual(2, length(ListenerSupChildren)),

    ChildIds = [Id || {Id, _, _, _} <- ListenerSupChildren],
    ?assert(lists:member(socket_acceptor_sup, ChildIds)),
    ?assert(lists:member(socket_listener, ChildIds)),

    ct:comment("Supervisor hierarchy is correct").

test_supervisor_children_count(_Config) ->
    RootSup = whereis(socket_sup),
    RootChildren = supervisor:which_children(RootSup),
    ?assertEqual(1, length(RootChildren)),

    ListenerSup = whereis(socket_listener_sup),
    ListenerChildren = supervisor:which_children(ListenerSup),
    ?assertEqual(2, length(ListenerChildren)),

    AcceptorSup = whereis(socket_acceptor_sup),
    AcceptorChildren = supervisor:which_children(AcceptorSup),
    ?assert(is_list(AcceptorChildren)),

    ct:comment("Supervisor children counts are correct").
