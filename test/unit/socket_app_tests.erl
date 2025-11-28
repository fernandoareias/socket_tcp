-module(socket_app_tests).

-include_lib("eunit/include/eunit.hrl").

-include("socket.hrl").

socket_app_test_() ->
    {foreach,
     fun setup/0,
     fun cleanup/1,
     [fun test_start_application/1, fun test_stop_application/1]}.

setup() ->
    case socket_app:start(normal, []) of
        {ok, Pid} ->
            Pid;
        {error, {already_started, Pid}} ->
            Pid
    end.

cleanup(Pid) ->
    socket_app:stop([]),
    case is_process_alive(Pid) of
        true ->
            unlink(Pid),
            exit(Pid, shutdown),
            timer:sleep(100);
        false ->
            ok
    end.

test_start_application(Pid) ->
    ?_assert(is_pid(Pid)).

test_stop_application(_Pid) ->
    Result = socket_app:stop([]),
    ?_assertEqual(ok, Result).
