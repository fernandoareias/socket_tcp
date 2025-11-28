-module(socket_listener_sup_tests).

-include_lib("eunit/include/eunit.hrl").

%%====================================================================
%% Tests for init/1 function
%%====================================================================

init_returns_ok_tuple_test() ->
    Result = socket_listener_sup:init([]),
    ?assertMatch({ok, {_, _}}, Result).

init_supervisor_strategy_test() ->
    {ok, {SupFlags, _ChildSpecs}} = socket_listener_sup:init([]),
    ?assertEqual(rest_for_one, maps:get(strategy, SupFlags)),
    ?assertEqual(10, maps:get(intensity, SupFlags)),
    ?assertEqual(60, maps:get(period, SupFlags)).

init_child_specifications_count_test() ->
    {ok, {_SupFlags, ChildSpecs}} = socket_listener_sup:init([]),
    ?assertEqual(2, length(ChildSpecs)).

%%====================================================================
%% Tests for socket_acceptor_sup child
%%====================================================================

init_socket_acceptor_sup_id_test() ->
    {ok, {_SupFlags, ChildSpecs}} = socket_listener_sup:init([]),
    [AcceptorSup, _Listener] = ChildSpecs,
    ?assertEqual(socket_acceptor_sup, maps:get(id, AcceptorSup)).

init_socket_acceptor_sup_start_test() ->
    {ok, {_SupFlags, ChildSpecs}} = socket_listener_sup:init([]),
    [AcceptorSup, _Listener] = ChildSpecs,
    ?assertEqual({socket_acceptor_sup, start_link, []}, maps:get(start, AcceptorSup)).

init_socket_acceptor_sup_restart_test() ->
    {ok, {_SupFlags, ChildSpecs}} = socket_listener_sup:init([]),
    [AcceptorSup, _Listener] = ChildSpecs,
    ?assertEqual(permanent, maps:get(restart, AcceptorSup)).

init_socket_acceptor_sup_shutdown_test() ->
    {ok, {_SupFlags, ChildSpecs}} = socket_listener_sup:init([]),
    [AcceptorSup, _Listener] = ChildSpecs,
    ?assertEqual(infinity, maps:get(shutdown, AcceptorSup)).

init_socket_acceptor_sup_type_test() ->
    {ok, {_SupFlags, ChildSpecs}} = socket_listener_sup:init([]),
    [AcceptorSup, _Listener] = ChildSpecs,
    ?assertEqual(supervisor, maps:get(type, AcceptorSup)).

init_socket_acceptor_sup_modules_test() ->
    {ok, {_SupFlags, ChildSpecs}} = socket_listener_sup:init([]),
    [AcceptorSup, _Listener] = ChildSpecs,
    ?assertEqual([socket_acceptor_sup], maps:get(modules, AcceptorSup)).

%%====================================================================
%% Tests for socket_listener child
%%====================================================================

init_socket_listener_id_test() ->
    {ok, {_SupFlags, ChildSpecs}} = socket_listener_sup:init([]),
    [_AcceptorSup, Listener] = ChildSpecs,
    ?assertEqual(socket_listener, maps:get(id, Listener)).

init_socket_listener_start_test() ->
    {ok, {_SupFlags, ChildSpecs}} = socket_listener_sup:init([]),
    [_AcceptorSup, Listener] = ChildSpecs,
    ?assertEqual({socket_listener, start_link, []}, maps:get(start, Listener)).

init_socket_listener_restart_test() ->
    {ok, {_SupFlags, ChildSpecs}} = socket_listener_sup:init([]),
    [_AcceptorSup, Listener] = ChildSpecs,
    ?assertEqual(permanent, maps:get(restart, Listener)).

init_socket_listener_shutdown_test() ->
    {ok, {_SupFlags, ChildSpecs}} = socket_listener_sup:init([]),
    [_AcceptorSup, Listener] = ChildSpecs,
    Shutdown = maps:get(shutdown, Listener),
    ?assert(is_integer(Shutdown)),
    ?assertEqual(10000, Shutdown).

init_socket_listener_type_test() ->
    {ok, {_SupFlags, ChildSpecs}} = socket_listener_sup:init([]),
    [_AcceptorSup, Listener] = ChildSpecs,
    ?assertEqual(worker, maps:get(type, Listener)).

init_socket_listener_modules_test() ->
    {ok, {_SupFlags, ChildSpecs}} = socket_listener_sup:init([]),
    [_AcceptorSup, Listener] = ChildSpecs,
    ?assertEqual([socket_listener], maps:get(modules, Listener)).

%%====================================================================
%% Tests for supervisor behavior
%%====================================================================

supervisor_spec_structure_test() ->
    {ok, {SupFlags, _ChildSpecs}} = socket_listener_sup:init([]),

    %% Verify all required fields are present
    ?assert(maps:is_key(strategy, SupFlags)),
    ?assert(maps:is_key(intensity, SupFlags)),
    ?assert(maps:is_key(period, SupFlags)),

    %% Verify field types
    ?assert(is_atom(maps:get(strategy, SupFlags))),
    ?assert(is_integer(maps:get(intensity, SupFlags))),
    ?assert(is_integer(maps:get(period, SupFlags))).

child_specs_structure_test() ->
    {ok, {_SupFlags, ChildSpecs}} = socket_listener_sup:init([]),

    %% Verify each child spec has required fields
    lists:foreach(fun(ChildSpec) ->
                     ?assert(maps:is_key(id, ChildSpec)),
                     ?assert(maps:is_key(start, ChildSpec)),
                     ?assert(maps:is_key(restart, ChildSpec)),
                     ?assert(maps:is_key(shutdown, ChildSpec)),
                     ?assert(maps:is_key(type, ChildSpec)),
                     ?assert(maps:is_key(modules, ChildSpec)),

                     %% Verify field types
                     ?assert(is_atom(maps:get(id, ChildSpec))),
                     ?assert(is_tuple(maps:get(start, ChildSpec))),
                     ?assert(is_atom(maps:get(restart, ChildSpec))),
                     ?assert(is_atom(maps:get(type, ChildSpec))),
                     ?assert(is_list(maps:get(modules, ChildSpec)))
                  end,
                  ChildSpecs).

%%====================================================================
%% Validation tests
%%====================================================================

valid_supervisor_strategy_test() ->
    {ok, {SupFlags, _ChildSpecs}} = socket_listener_sup:init([]),
    Strategy = maps:get(strategy, SupFlags),
    ValidStrategies = [one_for_one, one_for_all, rest_for_one, simple_one_for_one],
    ?assert(lists:member(Strategy, ValidStrategies)).

valid_restart_strategies_test() ->
    {ok, {_SupFlags, ChildSpecs}} = socket_listener_sup:init([]),
    ValidRestarts = [permanent, transient, temporary],

    lists:foreach(fun(ChildSpec) ->
                     Restart = maps:get(restart, ChildSpec),
                     ?assert(lists:member(Restart, ValidRestarts))
                  end,
                  ChildSpecs).

valid_child_types_test() ->
    {ok, {_SupFlags, ChildSpecs}} = socket_listener_sup:init([]),
    ValidTypes = [worker, supervisor],

    lists:foreach(fun(ChildSpec) ->
                     Type = maps:get(type, ChildSpec),
                     ?assert(lists:member(Type, ValidTypes))
                  end,
                  ChildSpecs).

intensity_is_positive_test() ->
    {ok, {SupFlags, _ChildSpecs}} = socket_listener_sup:init([]),
    Intensity = maps:get(intensity, SupFlags),
    ?assert(Intensity > 0).

period_is_positive_test() ->
    {ok, {SupFlags, _ChildSpecs}} = socket_listener_sup:init([]),
    Period = maps:get(period, SupFlags),
    ?assert(Period > 0).

%%====================================================================
%% Children order tests (important for rest_for_one strategy)
%%====================================================================

children_order_test() ->
    {ok, {_SupFlags, ChildSpecs}} = socket_listener_sup:init([]),
    ?assertEqual(2, length(ChildSpecs)),

    %% First child should be socket_acceptor_sup
    [FirstChild, SecondChild] = ChildSpecs,
    ?assertEqual(socket_acceptor_sup, maps:get(id, FirstChild)),

    %% Second child should be socket_listener
    ?assertEqual(socket_listener, maps:get(id, SecondChild)).

first_child_is_supervisor_test() ->
    {ok, {_SupFlags, ChildSpecs}} = socket_listener_sup:init([]),
    [FirstChild, _] = ChildSpecs,
    ?assertEqual(supervisor, maps:get(type, FirstChild)),
    ?assertEqual(infinity, maps:get(shutdown, FirstChild)).

second_child_is_worker_test() ->
    {ok, {_SupFlags, ChildSpecs}} = socket_listener_sup:init([]),
    [_, SecondChild] = ChildSpecs,
    ?assertEqual(worker, maps:get(type, SecondChild)),
    Shutdown = maps:get(shutdown, SecondChild),
    ?assert(is_integer(Shutdown)),
    ?assert(Shutdown > 0).

%%====================================================================
%% rest_for_one strategy specific tests
%%====================================================================

rest_for_one_strategy_test() ->
    {ok, {SupFlags, _ChildSpecs}} = socket_listener_sup:init([]),
    %% With rest_for_one strategy:
    %% - If socket_acceptor_sup crashes, socket_listener will be restarted too
    %% - If socket_listener crashes, only it will be restarted
    ?assertEqual(rest_for_one, maps:get(strategy, SupFlags)).

acceptor_sup_before_listener_test() ->
    {ok, {_SupFlags, ChildSpecs}} = socket_listener_sup:init([]),
    %% This order is important because socket_listener depends on socket_acceptor_sup
    [FirstChild, SecondChild] = ChildSpecs,
    ?assertEqual(socket_acceptor_sup, maps:get(id, FirstChild)),
    ?assertEqual(socket_listener, maps:get(id, SecondChild)).

%%====================================================================
%% Module metadata tests
%%====================================================================

module_exports_test() ->
    Exports = socket_listener_sup:module_info(exports),
    ?assert(lists:member({start_link, 0}, Exports)),
    ?assert(lists:member({init, 1}, Exports)).

module_attributes_test() ->
    Attributes = socket_listener_sup:module_info(attributes),
    Behaviours = proplists:get_value(behaviour, Attributes, []),
    ?assert(lists:member(supervisor, Behaviours)).

%%====================================================================
%% Shutdown timeout tests
%%====================================================================

supervisor_child_has_infinity_shutdown_test() ->
    {ok, {_SupFlags, ChildSpecs}} = socket_listener_sup:init([]),
    [AcceptorSup, _] = ChildSpecs,
    %% Supervisors should have infinity shutdown
    ?assertEqual(infinity, maps:get(shutdown, AcceptorSup)).

worker_child_has_timeout_shutdown_test() ->
    {ok, {_SupFlags, ChildSpecs}} = socket_listener_sup:init([]),
    [_, Listener] = ChildSpecs,
    %% Workers should have a numeric timeout
    Shutdown = maps:get(shutdown, Listener),
    ?assert(is_integer(Shutdown)),
    ?assert(Shutdown > 0).
