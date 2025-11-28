-module(socket_acceptor_sup).

-behaviour(supervisor).

-include("socket.hrl").

-export([start_link/0, init/1]).
-export([start_acceptor/2]).

-define(SERVER, ?MODULE).

start_link() ->
    supervisor:start_link({local, ?SERVER}, ?MODULE, []).

init([]) ->
    logger:info("Starting socket acceptor sup..."),

    SupFlags =
        #{strategy => simple_one_for_one,
          intensity => 10,
          period => 60},
    ChildSpecs =
        [#{id => socket_connection,
           start => {socket_connection, start_link, []},
           restart => temporary,
           shutdown => ?SHUTDOWN_TIMEOUT,
           type => worker,
           modules => [socket_connection]}],
    {ok, {SupFlags, ChildSpecs}}.

-spec start_acceptor(socket() | ssl:sslsocket(), socket() | ssl:sslsocket()) ->
                        ok | {error, Reason :: term()}.
start_acceptor(ClientSocket, ListenSocket) ->
    Args = [ClientSocket, ListenSocket],
    case supervisor:start_child(?MODULE, [Args]) of
        {ok, AcceptorPid} ->
            logger:info("Acceptor criado com PID ~p", [AcceptorPid]),
            case gen_tcp:controlling_process(ClientSocket, AcceptorPid) of
                ok ->
                    logger:info("Controle do socket transferido para o acceptor ~p", [AcceptorPid]),
                    {ok};
                {error, Reason} ->
                    logger:info("Falha ao transferir controle do socket para o acceptor: ~p",
                                [Reason]),
                    supervisor:terminate_child(?MODULE, AcceptorPid),
                    {error, Reason}
            end;
        {error, Reason} ->
            logger:error("Falha ao iniciar acceptor: ~p", [Reason]),
            {error, Reason}
    end.
