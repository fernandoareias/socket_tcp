-module(socket_listener).

-behaviour(gen_server).

-include("socket.hrl").

%% API
-export([start_link/0]).
-export([init/1, handle_call/3, handle_cast/2, handle_info/2, terminate/2,
         code_change/3]).

-define(MODULO_VERSAO, 1).

-vsn(?MODULO_VERSAO).

-define(DEFAULT_PORT, 8000).

-record(listener_state,
        {listening_socket :: socket() | undefined,
         acceptor_sup :: pid() | undefined,
         ref :: reference() | undefined}).

start_link() ->
    gen_server:start_link({local, ?MODULE}, ?MODULE, [], []).

init([]) ->
    logger:info("Initing socket listener..."),
    process_flag(trap_exit, true),
    case wait_for_acceptor_sup(5) of
        {ok, AcceptorSup} ->
            start_listening(AcceptorSup);
        {error, Reason} ->
            logger:error("Error in initializing acceptor supervisor: ~p", [Reason]),
            {stop, Reason}
    end.

handle_call(stop, _From, State) ->
    {stop, normal, stopped, State};
handle_call(_Request, _From, State) ->
    {reply, ok, State}.

handle_cast(_Msg, State) ->
    {noreply, State}.

-spec handle_info({inet_async, inet:socket(), reference(), {ok, inet:socket()}},
                  #listener_state{}) ->
                     {noreply, #listener_state{}} | {stop, term(), #listener_state{}}.
handle_info({inet_async, ListenSocket, Ref, {ok, ClientSocket}},
            #listener_state{listening_socket = ListenSocket,
                            ref = Ref,
                            acceptor_sup = _} =
                State) ->
    ?LOG_INFO("Nova conexão recebida de ~p", [inet:peername(ClientSocket)]),
    case set_sockopt(ListenSocket, ClientSocket) of
        ok ->
            case socket_acceptor_sup:start_acceptor(ClientSocket, ListenSocket) of
                {ok} ->
                    {ok, NewRef} = prim_inet:async_accept(ListenSocket, -1),
                    {noreply, State#listener_state{ref = NewRef}};
                {error, Reason} ->
                    ?LOG_ERROR("Falha ao iniciar acceptor: ~p", [Reason]),
                    gen_tcp:close(ClientSocket),
                    {stop, Reason, State}
            end;
        {error, Reason} ->
            ?LOG_ERROR("Erro ao configurar opções do socket: ~p", [Reason]),
            gen_tcp:close(ClientSocket),
            {stop, Reason, State}
    end;
handle_info({inet_async, _ListenSocket, _Ref, {error, Reason}}, State) ->
    ?LOG_ERROR("Erro ao aceitar conexão: ~p", [Reason]),
    {stop, Reason, State};
handle_info(_Info, State) ->
    ?LOG_INFO("Socket listener recebeu mensagem não tratada: ~p", [_Info]),
    {noreply, State}.

terminate(_Reason, #listener_state{listening_socket = ListenSocket}) ->
    ?LOG_INFO("Encerrando socket listener"),
    case ListenSocket of
        undefined ->
            ok;
        Socket ->
            gen_tcp:close(Socket)
    end,
    ok.

code_change(_OldVsn, State, _Extra) ->
    {ok, State}.

%%% @doc Aguarda até que o supervisor de acceptors esteja disponível.
%%%
%%% Esta função realiza tentativas periódicas para localizar o processo registrado como
%%% `rpc_server_http_acceptor_sup`. Se não encontrar após o número máximo de tentativas,
%%% retorna um erro. É útil durante a inicialização do servidor para garantir que os recursos
%%% necessários estejam disponíveis antes de prosseguir.
%%%
%%% @param Attempts integer() - Número máximo de tentativas restantes (começa com um valor positivo).
%%%
%%% @returns {ok, Pid} | {error, acceptor_supervisor_not_found}
%%%          Retorna `{ok, Pid}` se o supervisor for encontrado,
%%%          ou `{error, acceptor_supervisor_not_found}` caso contrário.
%%%
-spec wait_for_acceptor_sup(non_neg_integer()) ->
                               {ok, pid()} | {error, acceptor_supervisor_not_found}.
wait_for_acceptor_sup(0) ->
    {error, acceptor_supervisor_not_found};
wait_for_acceptor_sup(Attempts) ->
    case whereis(socket_acceptor_sup) of
        undefined ->
            timer:sleep(200),
            logger:info("Not find acceptor sup, try now..."),
            wait_for_acceptor_sup(Attempts - 1);
        Pid ->
            logger:info("Find acceptor sup."),
            {ok, Pid}
    end.

start_listening(AcceptorSup) ->
    Port = application:get_env(socket_listener, tcp_port, ?DEFAULT_PORT),
    logger:info("Try to listeing in the port ~p whith the options ~p",
                [Port, ?DEFAULT_TCP_LISTEN_OPTIONS]),
    handle_listening(gen_tcp:listen(Port, ?DEFAULT_TCP_LISTEN_OPTIONS), AcceptorSup).

%%% @doc Transfere as opções de socket do ListenSocket para o ClientSocket.
%%%
%%% Esta função é necessária para que o socket do cliente herde as configurações
%%% apropriadas do socket de escuta.
%%%
-spec set_sockopt(inet:socket(), inet:socket()) -> ok | {error, term()}.
set_sockopt(ListenSocket, ClientSocket) ->
    true = inet_db:register_socket(ClientSocket, inet_tcp),
    case prim_inet:getopts(ListenSocket,
                           [active, nodelay, keepalive, delay_send, priority, tos])
    of
        {ok, Opts} ->
            case prim_inet:setopts(ClientSocket, Opts) of
                ok ->
                    ok;
                Error ->
                    Error
            end;
        Error ->
            Error
    end.

handle_listening({error, Reason}, _) ->
    logger:error("Error on starting tcp listener: ~p", [Reason]),
    {stop, Reason};
handle_listening({ok, Socket}, AcceptorSup) ->
    case inet:sockname(Socket) of
        {ok, {_IP, Port}} ->
            logger:info("Socket listening on ~p:~p", [_IP, Port]),
            {ok, Ref} = prim_inet:async_accept(Socket, -1),
            {ok,
             #listener_state{listening_socket = Socket,
                             acceptor_sup = AcceptorSup,
                             ref = Ref}};
        {error, Reason} ->
            logger:error("Socket can't listening: ~p", [Reason]),
            gen_tcp:close(Socket),
            {stop, Reason}
    end.
