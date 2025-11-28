-module(socket_acceptor_sup_tests).

-include_lib("eunit/include/eunit.hrl").

%%====================================================================
%% Tests for init/1 function
%%====================================================================

init_returns_ok_tuple_test() ->
    Result = socket_acceptor_sup:init([]),
    ?assertMatch({ok, {_, _}}, Result).

init_supervisor_strategy_test() ->
    {ok, {SupFlags, _ChildSpecs}} = socket_acceptor_sup:init([]),
    ?assertEqual(simple_one_for_one, maps:get(strategy, SupFlags)),
    ?assertEqual(10, maps:get(intensity, SupFlags)),
    ?assertEqual(60, maps:get(period, SupFlags)).

init_child_specifications_count_test() ->
    {ok, {_SupFlags, ChildSpecs}} = socket_acceptor_sup:init([]),
    %% simple_one_for_one supervisors have exactly one child spec template
    ?assertEqual(1, length(ChildSpecs)).

%%====================================================================
%% Tests for socket_connection child specification
%%====================================================================

init_child_id_test() ->
    {ok, {_SupFlags, ChildSpecs}} = socket_acceptor_sup:init([]),
    [ChildSpec] = ChildSpecs,
    ?assertEqual(socket_connection, maps:get(id, ChildSpec)).

init_child_start_test() ->
    {ok, {_SupFlags, ChildSpecs}} = socket_acceptor_sup:init([]),
    [ChildSpec] = ChildSpecs,
    ?assertEqual({socket_connection, start_link, []}, maps:get(start, ChildSpec)).

init_child_restart_test() ->
    {ok, {_SupFlags, ChildSpecs}} = socket_acceptor_sup:init([]),
    [ChildSpec] = ChildSpecs,
    %% temporary restart is appropriate for connection workers
    ?assertEqual(temporary, maps:get(restart, ChildSpec)).

init_child_shutdown_test() ->
    {ok, {_SupFlags, ChildSpecs}} = socket_acceptor_sup:init([]),
    [ChildSpec] = ChildSpecs,
    Shutdown = maps:get(shutdown, ChildSpec),
    ?assert(is_integer(Shutdown)),
    ?assertEqual(10000, Shutdown).

init_child_type_test() ->
    {ok, {_SupFlags, ChildSpecs}} = socket_acceptor_sup:init([]),
    [ChildSpec] = ChildSpecs,
    ?assertEqual(worker, maps:get(type, ChildSpec)).

init_child_modules_test() ->
    {ok, {_SupFlags, ChildSpecs}} = socket_acceptor_sup:init([]),
    [ChildSpec] = ChildSpecs,
    ?assertEqual([socket_connection], maps:get(modules, ChildSpec)).

%%====================================================================
%% Tests for supervisor behavior
%%====================================================================

supervisor_spec_structure_test() ->
    {ok, {SupFlags, _ChildSpecs}} = socket_acceptor_sup:init([]),

    %% Verify all required fields are present
    ?assert(maps:is_key(strategy, SupFlags)),
    ?assert(maps:is_key(intensity, SupFlags)),
    ?assert(maps:is_key(period, SupFlags)),

    %% Verify field types
    ?assert(is_atom(maps:get(strategy, SupFlags))),
    ?assert(is_integer(maps:get(intensity, SupFlags))),
    ?assert(is_integer(maps:get(period, SupFlags))).

child_spec_structure_test() ->
    {ok, {_SupFlags, ChildSpecs}} = socket_acceptor_sup:init([]),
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
    {ok, {SupFlags, _ChildSpecs}} = socket_acceptor_sup:init([]),
    Strategy = maps:get(strategy, SupFlags),
    ValidStrategies = [one_for_one, one_for_all, rest_for_one, simple_one_for_one],
    ?assert(lists:member(Strategy, ValidStrategies)).

valid_restart_strategy_test() ->
    {ok, {_SupFlags, ChildSpecs}} = socket_acceptor_sup:init([]),
    [ChildSpec] = ChildSpecs,
    Restart = maps:get(restart, ChildSpec),
    ValidRestarts = [permanent, transient, temporary],
    ?assert(lists:member(Restart, ValidRestarts)).

valid_child_type_test() ->
    {ok, {_SupFlags, ChildSpecs}} = socket_acceptor_sup:init([]),
    [ChildSpec] = ChildSpecs,
    Type = maps:get(type, ChildSpec),
    ValidTypes = [worker, supervisor],
    ?assert(lists:member(Type, ValidTypes)).

intensity_is_positive_test() ->
    {ok, {SupFlags, _ChildSpecs}} = socket_acceptor_sup:init([]),
    Intensity = maps:get(intensity, SupFlags),
    ?assert(Intensity > 0).

period_is_positive_test() ->
    {ok, {SupFlags, _ChildSpecs}} = socket_acceptor_sup:init([]),
    Period = maps:get(period, SupFlags),
    ?assert(Period > 0).

%%====================================================================
%% simple_one_for_one specific tests
%%====================================================================

simple_one_for_one_strategy_test() ->
    {ok, {SupFlags, _ChildSpecs}} = socket_acceptor_sup:init([]),
    %% simple_one_for_one is used for dynamically created children
    %% where all children run the same code but with different parameters
    ?assertEqual(simple_one_for_one, maps:get(strategy, SupFlags)).

single_child_spec_template_test() ->
    {ok, {_SupFlags, ChildSpecs}} = socket_acceptor_sup:init([]),
    %% simple_one_for_one supervisors must have exactly one child spec
    ?assertEqual(1, length(ChildSpecs)).

child_is_worker_test() ->
    {ok, {_SupFlags, ChildSpecs}} = socket_acceptor_sup:init([]),
    [ChildSpec] = ChildSpecs,
    %% Connection handlers should be workers, not supervisors
    ?assertEqual(worker, maps:get(type, ChildSpec)).

child_restart_is_temporary_test() ->
    {ok, {_SupFlags, ChildSpecs}} = socket_acceptor_sup:init([]),
    [ChildSpec] = ChildSpecs,
    %% temporary restart means children are not restarted when they terminate
    %% This is appropriate for connection workers
    ?assertEqual(temporary, maps:get(restart, ChildSpec)).

%%====================================================================
%% Module metadata tests
%%====================================================================

module_exports_test() ->
    Exports = socket_acceptor_sup:module_info(exports),
    ?assert(lists:member({start_link, 0}, Exports)),
    ?assert(lists:member({init, 1}, Exports)),
    ?assert(lists:member({start_acceptor, 2}, Exports)).

module_attributes_test() ->
    Attributes = socket_acceptor_sup:module_info(attributes),
    Behaviours = proplists:get_value(behaviour, Attributes, []),
    ?assert(lists:member(supervisor, Behaviours)).

%%====================================================================
%% Shutdown timeout tests
%%====================================================================

worker_has_timeout_shutdown_test() ->
    {ok, {_SupFlags, ChildSpecs}} = socket_acceptor_sup:init([]),
    [ChildSpec] = ChildSpecs,
    %% Workers should have a numeric timeout
    Shutdown = maps:get(shutdown, ChildSpec),
    ?assert(is_integer(Shutdown)),
    ?assert(Shutdown > 0),
    ?assertEqual(10000, Shutdown).

%%====================================================================
%% Child specification completeness tests
%%====================================================================

child_spec_has_correct_start_mfa_test() ->
    {ok, {_SupFlags, ChildSpecs}} = socket_acceptor_sup:init([]),
    [ChildSpec] = ChildSpecs,
    {Module, Function, Args} = maps:get(start, ChildSpec),
    ?assertEqual(socket_connection, Module),
    ?assertEqual(start_link, Function),
    ?assertEqual([], Args).

child_spec_modules_list_test() ->
    {ok, {_SupFlags, ChildSpecs}} = socket_acceptor_sup:init([]),
    [ChildSpec] = ChildSpecs,
    Modules = maps:get(modules, ChildSpec),
    ?assert(is_list(Modules)),
    ?assertEqual(1, length(Modules)),
    ?assertEqual([socket_connection], Modules).

%%====================================================================
%% Strategy implications tests
%%====================================================================

simple_one_for_one_allows_dynamic_children_test() ->
    {ok, {SupFlags, ChildSpecs}} = socket_acceptor_sup:init([]),
    Strategy = maps:get(strategy, SupFlags),

    %% simple_one_for_one strategy means:
    %% 1. All children are added dynamically via start_child
    %% 2. All children run the same code (socket_connection)
    %% 3. Children can have different arguments
    ?assertEqual(simple_one_for_one, Strategy),
    ?assertEqual(1, length(ChildSpecs)).

temporary_restart_means_no_automatic_restart_test() ->
    {ok, {_SupFlags, ChildSpecs}} = socket_acceptor_sup:init([]),
    [ChildSpec] = ChildSpecs,
    Restart = maps:get(restart, ChildSpec),

    %% temporary restart means children are never restarted
    %% This is appropriate for connection workers that should terminate
    %% when the connection closes
    ?assertEqual(temporary, Restart).

%%====================================================================
%% Intensity and period tests
%%====================================================================

supervisor_restart_intensity_test() ->
    {ok, {SupFlags, _ChildSpecs}} = socket_acceptor_sup:init([]),
    Intensity = maps:get(intensity, SupFlags),
    Period = maps:get(period, SupFlags),

    %% Intensity 10 in 60 seconds means the supervisor allows
    %% up to 10 restarts in 60 seconds before giving up
    ?assertEqual(10, Intensity),
    ?assertEqual(60, Period).

%%====================================================================
%% Integration-style tests
%%====================================================================

supervisor_configuration_is_valid_test() ->
    {ok, {SupFlags, ChildSpecs}} = socket_acceptor_sup:init([]),

    %% Verify the complete configuration makes sense
    ?assertEqual(simple_one_for_one, maps:get(strategy, SupFlags)),
    ?assertEqual(1, length(ChildSpecs)),

    [ChildSpec] = ChildSpecs,
    ?assertEqual(socket_connection, maps:get(id, ChildSpec)),
    ?assertEqual(temporary, maps:get(restart, ChildSpec)),
    ?assertEqual(worker, maps:get(type, ChildSpec)).
