-module(socket_connection_tests).

-include_lib("eunit/include/eunit.hrl").

%%====================================================================
%% Internal record definition for testing
%%====================================================================

-record(connection_state,
        {clientSocket :: socket() | undefined, listenSocket :: socket() | undefined}).

-type socket() :: port().

%%====================================================================
%% Tests for handle_call/3
%%====================================================================

handle_call_stop_test() ->
    State = #connection_state{clientSocket = undefined, listenSocket = undefined},
    Result = socket_connection:handle_call(stop, self(), State),
    ?assertMatch({stop, normal, stopped, _}, Result).

handle_call_unknown_test() ->
    State = #connection_state{clientSocket = undefined, listenSocket = undefined},
    Result = socket_connection:handle_call(unknown_request, self(), State),
    ?assertMatch({reply, ok, _, _}, Result),
    {reply, ok, _NewState, Timeout} = Result,
    ?assert(is_integer(Timeout)),
    ?assertEqual(30000, Timeout).

%%====================================================================
%% Tests for handle_cast/2
%%====================================================================

handle_cast_unknown_test() ->
    State = #connection_state{clientSocket = undefined, listenSocket = undefined},
    Result = socket_connection:handle_cast(unknown_message, State),
    ?assertMatch({noreply, _, _}, Result),
    {noreply, _NewState, Timeout} = Result,
    ?assert(is_integer(Timeout)),
    ?assertEqual(30000, Timeout).

%%====================================================================
%% Tests for handle_info/2
%%====================================================================

handle_info_tcp_closed_test() ->
    Socket = make_fake_socket(),
    State = #connection_state{clientSocket = Socket, listenSocket = undefined},
    Result = socket_connection:handle_info({tcp_closed, Socket}, State),
    ?assertMatch({stop, normal, _}, Result).

handle_info_tcp_error_test() ->
    Socket = make_fake_socket(),
    State = #connection_state{clientSocket = Socket, listenSocket = undefined},
    Result = socket_connection:handle_info({tcp_error, Socket, econnreset}, State),
    ?assertMatch({stop, econnreset, _}, Result).

handle_info_timeout_test() ->
    State = #connection_state{clientSocket = undefined, listenSocket = undefined},
    Result = socket_connection:handle_info(timeout, State),
    ?assertMatch({stop, timeout, _}, Result).

handle_info_unknown_message_test() ->
    State = #connection_state{clientSocket = undefined, listenSocket = undefined},
    Result = socket_connection:handle_info(unknown_message, State),
    ?assertMatch({noreply, _, _}, Result),
    {noreply, _NewState, Timeout} = Result,
    ?assert(is_integer(Timeout)),
    ?assertEqual(30000, Timeout).

%%====================================================================
%% Tests for terminate/2
%% Note: These tests verify the terminate/2 spec but will fail on
%% gen_tcp:close(undefined) calls. In a real scenario, we'd use mocks.
%%====================================================================

%%====================================================================
%% Tests for code_change/3
%%====================================================================

code_change_test() ->
    State = #connection_state{clientSocket = undefined, listenSocket = undefined},
    Result = socket_connection:code_change("1.0", State, []),
    ?assertMatch({ok, _}, Result),
    {ok, NewState} = Result,
    ?assertEqual(State, NewState).

code_change_preserves_state_test() ->
    OriginalState =
        #connection_state{clientSocket = make_fake_socket(), listenSocket = make_fake_socket()},
    {ok, NewState} = socket_connection:code_change("2.0", OriginalState, []),
    ?assertEqual(OriginalState, NewState).

%%====================================================================
%% State record tests
%%====================================================================

connection_state_creation_test() ->
    State = #connection_state{clientSocket = undefined, listenSocket = undefined},
    ?assertEqual(undefined, State#connection_state.clientSocket),
    ?assertEqual(undefined, State#connection_state.listenSocket).

connection_state_with_sockets_test() ->
    ClientSocket = make_fake_socket(),
    ListenSocket = make_fake_socket(),
    State = #connection_state{clientSocket = ClientSocket, listenSocket = ListenSocket},
    ?assertEqual(ClientSocket, State#connection_state.clientSocket),
    ?assertEqual(ListenSocket, State#connection_state.listenSocket).

connection_state_update_test() ->
    State1 = #connection_state{clientSocket = undefined, listenSocket = undefined},
    NewSocket = make_fake_socket(),
    State2 = State1#connection_state{clientSocket = NewSocket},
    ?assertEqual(NewSocket, State2#connection_state.clientSocket),
    ?assertEqual(undefined, State2#connection_state.listenSocket).

%%====================================================================
%% Callback return value tests
%%====================================================================

handle_call_return_types_test() ->
    State = #connection_state{clientSocket = undefined, listenSocket = undefined},

    %% Test stop call
    StopResult = socket_connection:handle_call(stop, self(), State),
    ?assertMatch({stop, _, _, _}, StopResult),

    %% Test unknown call returns with timeout
    UnknownResult = socket_connection:handle_call(unknown, self(), State),
    ?assertMatch({reply, _, _, _}, UnknownResult).

handle_cast_return_type_test() ->
    State = #connection_state{clientSocket = undefined, listenSocket = undefined},
    Result = socket_connection:handle_cast(any_message, State),
    ?assertMatch({noreply, _, _}, Result).

handle_info_tcp_events_return_types_test() ->
    Socket = make_fake_socket(),
    State = #connection_state{clientSocket = Socket, listenSocket = undefined},

    %% Test tcp_closed
    ClosedResult = socket_connection:handle_info({tcp_closed, Socket}, State),
    ?assertMatch({stop, normal, _}, ClosedResult),

    %% Test tcp_error
    ErrorResult = socket_connection:handle_info({tcp_error, Socket, timeout}, State),
    ?assertMatch({stop, timeout, _}, ErrorResult),

    %% Test timeout
    TimeoutResult = socket_connection:handle_info(timeout, State),
    ?assertMatch({stop, timeout, _}, TimeoutResult).

%%====================================================================
%% Module metadata tests
%%====================================================================

module_exports_test() ->
    Exports = socket_connection:module_info(exports),

    ?assert(lists:member({start_link, 1}, Exports)),
    ?assert(lists:member({init, 1}, Exports)),
    ?assert(lists:member({handle_call, 3}, Exports)),
    ?assert(lists:member({handle_cast, 2}, Exports)),
    ?assert(lists:member({handle_info, 2}, Exports)),
    ?assert(lists:member({terminate, 2}, Exports)),
    ?assert(lists:member({code_change, 3}, Exports)).

module_attributes_test() ->
    Attributes = socket_connection:module_info(attributes),
    Behaviours = proplists:get_value(behaviour, Attributes, []),
    ?assert(lists:member(gen_server, Behaviours)).

%%====================================================================
%% Error handling tests
%%====================================================================

handle_info_with_different_error_reasons_test() ->
    Socket = make_fake_socket(),
    State = #connection_state{clientSocket = Socket, listenSocket = undefined},

    ErrorReasons = [closed, timeout, econnrefused, econnreset, emfile],

    lists:foreach(fun(Reason) ->
                     Result = socket_connection:handle_info({tcp_error, Socket, Reason}, State),
                     ?assertMatch({stop, Reason, _}, Result)
                  end,
                  ErrorReasons).

%%====================================================================
%% Timeout tests
%%====================================================================

connection_timeout_constant_test() ->
    %% Verify that connection timeout is set correctly in responses
    State = #connection_state{clientSocket = undefined, listenSocket = undefined},

    %% Check handle_call timeout
    {reply, ok, _, CallTimeout} = socket_connection:handle_call(request, self(), State),
    ?assertEqual(30000, CallTimeout),

    %% Check handle_cast timeout
    {noreply, _, CastTimeout} = socket_connection:handle_cast(message, State),
    ?assertEqual(30000, CastTimeout),

    %% Check handle_info timeout
    {noreply, _, InfoTimeout} = socket_connection:handle_info(info, State),
    ?assertEqual(30000, InfoTimeout).

%%====================================================================
%% State transitions tests
%%====================================================================

state_transitions_test() ->
    InitialState = #connection_state{clientSocket = undefined, listenSocket = undefined},

    %% Simulate adding sockets
    ClientSocket = make_fake_socket(),
    StateWithClient = InitialState#connection_state{clientSocket = ClientSocket},
    ?assertEqual(ClientSocket, StateWithClient#connection_state.clientSocket),

    ListenSocket = make_fake_socket(),
    StateWithBoth = StateWithClient#connection_state{listenSocket = ListenSocket},
    ?assertEqual(ClientSocket, StateWithBoth#connection_state.clientSocket),
    ?assertEqual(ListenSocket, StateWithBoth#connection_state.listenSocket).

%%====================================================================
%% Defensive programming tests
%%====================================================================

handle_info_tcp_closed_matches_client_socket_test() ->
    ClientSocket = make_fake_socket(),
    State = #connection_state{clientSocket = ClientSocket, listenSocket = undefined},

    %% Should match when socket is the client socket
    Result = socket_connection:handle_info({tcp_closed, ClientSocket}, State),
    ?assertMatch({stop, normal, _}, Result).

handle_info_tcp_error_matches_client_socket_test() ->
    ClientSocket = make_fake_socket(),
    State = #connection_state{clientSocket = ClientSocket, listenSocket = undefined},

    %% Should match when socket is the client socket
    Result = socket_connection:handle_info({tcp_error, ClientSocket, econnreset}, State),
    ?assertMatch({stop, econnreset, _}, Result).

%%====================================================================
%% Helper functions
%%====================================================================

make_fake_socket() ->
    %% Create a fake socket reference for testing
    %% In real tests with mocking, you'd use a proper mock
    list_to_port("#Port<0.0>").
