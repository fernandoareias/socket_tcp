-module(socket_listener_sup).

-behaviour(supervisor).

-include("socket.hrl").

-export([start_link/0]).
-export([init/1]).

-define(SERVER, ?MODULE).
-define(MODULO_VERSAO, 1).

-vsn(?MODULO_VERSAO).

%%% @doc Inicia o supervisor principal.
%%%
%%% @returns {ok, pid()} | {error, term()}
start_link() ->
    supervisor:start_link({local, ?SERVER}, ?MODULE, []).

%%% @doc Callback de inicialização do supervisor.
%%%
%%% @returns {ok, {supervisor:sup_flags(), [supervisor:child_spec()]}}
-spec init([]) -> {ok, {supervisor:sup_flags(), [supervisor:child_spec()]}}.
init([]) ->
    SupFlags =
        #{strategy => rest_for_one,
          intensity => 10,
          period => 60},
    ChildSpecs =
        [#{id => socket_acceptor_sup,
           start => {socket_acceptor_sup, start_link, []},
           restart => permanent,
           shutdown => infinity,
           type => supervisor,
           modules => [socket_acceptor_sup]},
         #{id => socket_listener,
           start => {socket_listener, start_link, []},
           restart => permanent,
           shutdown => ?SHUTDOWN_TIMEOUT,
           type => worker,
           modules => [socket_listener]}],
    {ok, {SupFlags, ChildSpecs}}.
