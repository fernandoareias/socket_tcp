-module(socket_sup_tests).

-include_lib("eunit/include/eunit.hrl").

%%====================================================================
%% Tests for init/1 function
%%====================================================================

init_returns_ok_tuple_test() ->
    Result = socket_sup:init([]),
    ?assertMatch({ok, {_, _}}, Result).

init_supervisor_strategy_test() ->
    {ok, {SupervisorSpec, _ChildSpecs}} = socket_sup:init([]),
    ?assertEqual(one_for_one, maps:get(strategy, SupervisorSpec)),
    ?assertEqual(10, maps:get(intensity, SupervisorSpec)),
    ?assertEqual(60, maps:get(period, SupervisorSpec)).

init_child_specifications_count_test() ->
    {ok, {_SupervisorSpec, ChildSpecs}} = socket_sup:init([]),
    ?assertEqual(1, length(ChildSpecs)).

init_child_id_test() ->
    {ok, {_SupervisorSpec, ChildSpecs}} = socket_sup:init([]),
    [ChildSpec] = ChildSpecs,
    ?assertEqual(socket_listener_sup, maps:get(id, ChildSpec)).

init_child_start_test() ->
    {ok, {_SupervisorSpec, ChildSpecs}} = socket_sup:init([]),
    [ChildSpec] = ChildSpecs,
    ?assertEqual({socket_listener_sup, start_link, []}, maps:get(start, ChildSpec)).

init_child_restart_test() ->
    {ok, {_SupervisorSpec, ChildSpecs}} = socket_sup:init([]),
    [ChildSpec] = ChildSpecs,
    ?assertEqual(permanent, maps:get(restart, ChildSpec)).

init_child_shutdown_test() ->
    {ok, {_SupervisorSpec, ChildSpecs}} = socket_sup:init([]),
    [ChildSpec] = ChildSpecs,
    ?assertEqual(infinity, maps:get(shutdown, ChildSpec)).

init_child_type_test() ->
    {ok, {_SupervisorSpec, ChildSpecs}} = socket_sup:init([]),
    [ChildSpec] = ChildSpecs,
    ?assertEqual(supervisor, maps:get(type, ChildSpec)).

init_child_modules_test() ->
    {ok, {_SupervisorSpec, ChildSpecs}} = socket_sup:init([]),
    [ChildSpec] = ChildSpecs,
    ?assertEqual([socket_listener_sup], maps:get(modules, ChildSpec)).

%%====================================================================
%% Tests for supervisor behavior
%%====================================================================

supervisor_spec_structure_test() ->
    {ok, {SupervisorSpec, _ChildSpecs}} = socket_sup:init([]),

    %% Verify all required fields are present
    ?assert(maps:is_key(strategy, SupervisorSpec)),
    ?assert(maps:is_key(intensity, SupervisorSpec)),
    ?assert(maps:is_key(period, SupervisorSpec)),

    %% Verify field types
    ?assert(is_atom(maps:get(strategy, SupervisorSpec))),
    ?assert(is_integer(maps:get(intensity, SupervisorSpec))),
    ?assert(is_integer(maps:get(period, SupervisorSpec))).

child_spec_structure_test() ->
    {ok, {_SupervisorSpec, ChildSpecs}} = socket_sup:init([]),
    [ChildSpec] = ChildSpecs,

    %% Verify all required fields are present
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
    ?assert(is_list(maps:get(modules, ChildSpec))).

%%====================================================================
%% Validation tests
%%====================================================================

valid_supervisor_strategy_test() ->
    {ok, {SupervisorSpec, _ChildSpecs}} = socket_sup:init([]),
    Strategy = maps:get(strategy, SupervisorSpec),
    ValidStrategies = [one_for_one, one_for_all, rest_for_one, simple_one_for_one],
    ?assert(lists:member(Strategy, ValidStrategies)).

valid_restart_strategy_test() ->
    {ok, {_SupervisorSpec, ChildSpecs}} = socket_sup:init([]),
    [ChildSpec] = ChildSpecs,
    Restart = maps:get(restart, ChildSpec),
    ValidRestarts = [permanent, transient, temporary],
    ?assert(lists:member(Restart, ValidRestarts)).

valid_child_type_test() ->
    {ok, {_SupervisorSpec, ChildSpecs}} = socket_sup:init([]),
    [ChildSpec] = ChildSpecs,
    Type = maps:get(type, ChildSpec),
    ValidTypes = [worker, supervisor],
    ?assert(lists:member(Type, ValidTypes)).

intensity_is_positive_test() ->
    {ok, {SupervisorSpec, _ChildSpecs}} = socket_sup:init([]),
    Intensity = maps:get(intensity, SupervisorSpec),
    ?assert(Intensity > 0).

period_is_positive_test() ->
    {ok, {SupervisorSpec, _ChildSpecs}} = socket_sup:init([]),
    Period = maps:get(period, SupervisorSpec),
    ?assert(Period > 0).
