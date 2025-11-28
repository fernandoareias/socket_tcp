-ifndef(SOCKET_HRL).

-define(SOCKET_HRL, true).

-include_lib("kernel/include/logger.hrl").

%% Types
-type socket() :: port().

%% Application environment keys
-define(TCP_PORT, tcp_port).
-define(TCP_LISTEN_OPTIONS, tcp_listen_options).
-define(TCP_CONNECTION_OPTIONS, tcp_connection_options).
%% Default values
-define(DEFAULT_TCP_PORT, 8583).
-define(DEFAULT_TCP_LISTEN_OPTIONS,
        [binary,
         {packet, 2},
         {reuseaddr, true},
         {active, false},
         {backlog, 2048},
         {nodelay, true},
         {keepalive, true},
         {send_timeout, 30000},
         {send_timeout_close, true},
         {ip, {0, 0, 0, 0}},
         {high_watermark, 131072},
         {low_watermark, 65536}]).
-define(DEFAULT_TCP_CONNECTION_OPTIONS,
        [binary,
         {packet, 2},
         {active, once},
         {nodelay, true},
         {keepalive, true},
         {send_timeout, 3000},
         {send_timeout_close, true},
         {exit_on_close, false},
         {sndbuf, 131072},
         {recbuf, 131072},
         {buffer, 131072},
         {high_msgq_watermark, 1000},
         {low_msgq_watermark, 100}]).

%% ============================================================================
%% TIMEOUTS
%% ============================================================================

%% Timeout para aceitar nova conexão (accept/1)
-define(ACCEPT_TIMEOUT, 1000).
%% Timeout de inatividade da conexão (tempo máximo sem receber dados)
-define(CONNECTION_TIMEOUT, 30000).
%% Timeout para processar uma mensagem ISO 8583 completa
-define(HANDLER_TIMEOUT, 4000).
%% Timeout para comunicação com Emissor (forward)
-define(ISSUER_TIMEOUT, 2000).
%% Timeout para Stand-in Mode (quando emissor não responde)
-define(STANDIN_TIMEOUT, 500).
%% Timeout para operações de banco de dados
-define(DB_TIMEOUT, 100).
%% Timeout para envio de resposta ao socket
-define(SEND_TIMEOUT, 3000).
%% Timeout para leitura do socket (recv)
-define(RECV_TIMEOUT, 5000).
%% Timeout para processamento síncrono (gen_server:call)
-define(CALL_TIMEOUT, 5000).
%% Timeout para shutdown gracioso
-define(SHUTDOWN_TIMEOUT, 10000).

-endif.
