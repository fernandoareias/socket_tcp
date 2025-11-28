-module(socket_sup).

-behaviour(supervisor).

%% API
-export([start_link/0]).
-export([init/1]).

start_link() ->
    supervisor:start_link({local, ?MODULE}, ?MODULE, []).

init(_Args) ->
    SupervisorSpecification =
        #{strategy => one_for_one,
          intensity => 10,
          period => 60},

    ChildSpecifications =
        [#{id => socket_listener_sup,
           start => {socket_listener_sup, start_link, []},
           restart => permanent,
           shutdown => infinity,
           type => supervisor,
           modules => [socket_listener_sup]}],

    {ok, {SupervisorSpecification, ChildSpecifications}}.
