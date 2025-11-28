-module(socket_listener_tests).

-include_lib("eunit/include/eunit.hrl").

%%====================================================================
%% Internal record definition for testing
%%====================================================================

-record(listener_state,
        {listening_socket :: socket() | undefined,
         acceptor_sup :: pid() | undefined,
         ref :: reference() | undefined}).

-type socket() :: port().

%%====================================================================
%% Tests for handle_call/3
%%====================================================================

handle_call_stop_test() ->
    State =
        #listener_state{listening_socket = undefined,
                        acceptor_sup = undefined,
                        ref = undefined},
    Result = socket_listener:handle_call(stop, self(), State),
    ?assertMatch({stop, normal, stopped, _}, Result).

handle_call_unknown_test() ->
    State =
        #listener_state{listening_socket = undefined,
                        acceptor_sup = undefined,
                        ref = undefined},
    Result = socket_listener:handle_call(unknown_request, self(), State),
    ?assertMatch({reply, ok, _}, Result).

%%====================================================================
%% Tests for handle_cast/2
%%====================================================================

handle_cast_any_message_test() ->
    State =
        #listener_state{listening_socket = undefined,
                        acceptor_sup = undefined,
                        ref = undefined},
    Result = socket_listener:handle_cast(some_message, State),
    ?assertMatch({noreply, _}, Result).

%%====================================================================
%% Tests for handle_info/2
%%====================================================================

handle_info_unknown_message_test() ->
    State =
        #listener_state{listening_socket = undefined,
                        acceptor_sup = undefined,
                        ref = undefined},
    Result = socket_listener:handle_info(unknown_message, State),
    ?assertMatch({noreply, _}, Result).

handle_info_inet_async_error_test() ->
    State =
        #listener_state{listening_socket = undefined,
                        acceptor_sup = undefined,
                        ref = undefined},
    Result =
        socket_listener:handle_info({inet_async, undefined, undefined, {error, closed}}, State),
    ?assertMatch({stop, closed, _}, Result).

%%====================================================================
%% Tests for terminate/2
%%====================================================================

terminate_with_undefined_socket_test() ->
    State =
        #listener_state{listening_socket = undefined,
                        acceptor_sup = undefined,
                        ref = undefined},
    Result = socket_listener:terminate(normal, State),
    ?assertEqual(ok, Result).

%%====================================================================
%% Tests for code_change/3
%%====================================================================

code_change_test() ->
    State =
        #listener_state{listening_socket = undefined,
                        acceptor_sup = undefined,
                        ref = undefined},
    Result = socket_listener:code_change("1.0", State, []),
    ?assertMatch({ok, _}, Result),
    {ok, NewState} = Result,
    ?assertEqual(State, NewState).

%%====================================================================
%% State record tests
%%====================================================================

listener_state_creation_test() ->
    %% Test that we can create a listener_state record
    State =
        #listener_state{listening_socket = undefined,
                        acceptor_sup = self(),
                        ref = make_ref()},
    ?assertEqual(undefined, State#listener_state.listening_socket),
    ?assertEqual(self(), State#listener_state.acceptor_sup),
    ?assert(is_reference(State#listener_state.ref)).

listener_state_update_test() ->
    %% Test that we can update listener_state fields
    Ref1 = make_ref(),
    Ref2 = make_ref(),
    State1 =
        #listener_state{listening_socket = undefined,
                        acceptor_sup = undefined,
                        ref = Ref1},
    State2 = State1#listener_state{ref = Ref2},
    ?assertEqual(Ref2, State2#listener_state.ref),
    ?assertNotEqual(Ref1, State2#listener_state.ref).

%%====================================================================
%% Callback return value tests
%%====================================================================

handle_call_return_types_test() ->
    State =
        #listener_state{listening_socket = undefined,
                        acceptor_sup = undefined,
                        ref = undefined},

    %% Test stop call
    StopResult = socket_listener:handle_call(stop, self(), State),
    ?assertMatch({stop, _, _, _}, StopResult),

    %% Test unknown call
    UnknownResult = socket_listener:handle_call(unknown, self(), State),
    ?assertMatch({reply, _, _}, UnknownResult).

handle_cast_return_type_test() ->
    State =
        #listener_state{listening_socket = undefined,
                        acceptor_sup = undefined,
                        ref = undefined},
    Result = socket_listener:handle_cast(any_message, State),
    ?assertMatch({noreply, _}, Result).

handle_info_return_types_test() ->
    State =
        #listener_state{listening_socket = undefined,
                        acceptor_sup = undefined,
                        ref = undefined},

    %% Test unknown info
    UnknownResult = socket_listener:handle_info(unknown, State),
    ?assertMatch({noreply, _}, UnknownResult),

    %% Test error info
    ErrorResult =
        socket_listener:handle_info({inet_async, undefined, undefined, {error, timeout}}, State),
    ?assertMatch({stop, _, _}, ErrorResult).

%%====================================================================
%% Module metadata tests
%%====================================================================

module_exports_test() ->
    %% Test that required functions are exported
    Exports = socket_listener:module_info(exports),

    ?assert(lists:member({start_link, 0}, Exports)),
    ?assert(lists:member({init, 1}, Exports)),
    ?assert(lists:member({handle_call, 3}, Exports)),
    ?assert(lists:member({handle_cast, 2}, Exports)),
    ?assert(lists:member({handle_info, 2}, Exports)),
    ?assert(lists:member({terminate, 2}, Exports)),
    ?assert(lists:member({code_change, 3}, Exports)).

module_attributes_test() ->
    %% Test that module has correct behaviour
    Attributes = socket_listener:module_info(attributes),
    Behaviours = proplists:get_value(behaviour, Attributes, []),
    ?assert(lists:member(gen_server, Behaviours)).

%%====================================================================
%% Integration-style tests (without actual socket creation)
%%====================================================================

state_transitions_test() ->
    %% Test state transitions through various operations
    InitialState =
        #listener_state{listening_socket = undefined,
                        acceptor_sup = undefined,
                        ref = undefined},

    %% Simulate adding a reference
    Ref = make_ref(),
    StateWithRef = InitialState#listener_state{ref = Ref},
    ?assertEqual(Ref, StateWithRef#listener_state.ref),

    %% Simulate adding acceptor sup
    AcceptorSup = self(),
    StateWithSup = StateWithRef#listener_state{acceptor_sup = AcceptorSup},
    ?assertEqual(AcceptorSup, StateWithSup#listener_state.acceptor_sup),

    %% Verify all fields are set correctly
    ?assertEqual(undefined, StateWithSup#listener_state.listening_socket),
    ?assertEqual(AcceptorSup, StateWithSup#listener_state.acceptor_sup),
    ?assertEqual(Ref, StateWithSup#listener_state.ref).

%%====================================================================
%% Error handling tests
%%====================================================================

handle_info_with_error_reasons_test() ->
    State =
        #listener_state{listening_socket = undefined,
                        acceptor_sup = undefined,
                        ref = undefined},

    ErrorReasons = [closed, timeout, econnrefused, emfile],

    lists:foreach(fun(Reason) ->
                     Result =
                         socket_listener:handle_info({inet_async,
                                                      undefined,
                                                      undefined,
                                                      {error, Reason}},
                                                     State),
                     ?assertMatch({stop, Reason, _}, Result)
                  end,
                  ErrorReasons).

%%====================================================================
%% Defensive programming tests
%%====================================================================

terminate_handles_undefined_socket_test() ->
    %% Test that terminate handles undefined socket gracefully
    State = #listener_state{listening_socket = undefined},
    ?assertEqual(ok, socket_listener:terminate(normal, State)),
    ?assertEqual(ok, socket_listener:terminate(shutdown, State)),
    ?assertEqual(ok, socket_listener:terminate({shutdown, reason}, State)).

code_change_preserves_state_test() ->
    %% Test that code_change preserves state structure
    OriginalState =
        #listener_state{listening_socket = undefined,
                        acceptor_sup = self(),
                        ref = make_ref()},
    {ok, NewState} = socket_listener:code_change("1.0", OriginalState, []),
    ?assertEqual(OriginalState, NewState).
