# Socket Acceptor

A TCP socket acceptor application built with Erlang/OTP, designed for handling concurrent client connections with robust supervision and timeout management.

## Overview

Socket Acceptor is an OTP application that provides a scalable TCP server infrastructure. It implements asynchronous connection handling using `prim_inet:async_accept/2`, enabling efficient management of multiple simultaneous client connections without blocking the acceptor process.

## Features

- **Asynchronous Connection Acceptance**: Non-blocking socket acceptance using `prim_inet:async_accept/2`
- **Concurrent Connection Handling**: Each client connection is managed by a dedicated `gen_server` process
- **Robust Supervision Tree**: OTP-compliant supervisor hierarchy for fault tolerance
- **Configurable Timeouts**: Fine-grained timeout control for connections, handlers, and database operations
- **Production-Ready TCP Options**: Optimized socket configuration for high-throughput scenarios
- **Connection Lifecycle Management**: Automatic cleanup and resource management
- **Logging Infrastructure**: Integrated logging via Lager for monitoring and debugging

## Architecture

The application follows a standard OTP supervision pattern:

```
socket_sup (top-level supervisor)
├── socket_listener (gen_server - accepts connections)
└── socket_acceptor_sup (supervisor - manages connections)
    └── socket_connection (gen_server - one per client)
```

### Components

- **socket_app**: Application entry point implementing the `application` behaviour
- **socket_sup**: Top-level supervisor managing the entire application
- **socket_listener**: Connection acceptor implementing asynchronous socket acceptance
- **socket_acceptor_sup**: Supervisor for client connection processes
- **socket_connection**: Individual connection handler implementing the `gen_server` behaviour

## Requirements

- Erlang/OTP 24 or later
- Rebar3 (build tool)

## Dependencies

- **lager** (3.9.2): Logging framework

## Installation

Clone the repository:

```bash
git clone https://github.com/fernandoareias/socket_tcp
cd socket_acceptor
```

Fetch dependencies:

```bash
rebar3 get-deps
```

Compile the application:

```bash
rebar3 compile
```

## Configuration

### TCP Port

Configure the listening port in your application environment:

```erlang
{socket_listener, [
    {tcp_port, 8583}
]}
```

Default port: `8583`

### Socket Options

The application provides two sets of TCP options:

#### Listen Socket Options

Configured via `DEFAULT_TCP_LISTEN_OPTIONS` in [socket.hrl](include/socket.hrl):

- Binary mode with 2-byte packet length header
- Address reuse enabled
- Backlog of 2048 connections
- TCP nodelay and keepalive enabled
- 30-second send timeout
- Watermarks: high (131072), low (65536)

#### Connection Socket Options

Configured via `DEFAULT_TCP_CONNECTION_OPTIONS` in [socket.hrl](include/socket.hrl):

- Binary mode with 2-byte packet length header
- Active once mode for flow control
- TCP nodelay and keepalive enabled
- 3-second send timeout
- Buffer sizes: 131072 bytes
- Message queue watermarks: high (1000), low (100)

### Timeouts

All timeouts are configurable in [socket.hrl](include/socket.hrl):

| Timeout | Default | Description |
|---------|---------|-------------|
| `ACCEPT_TIMEOUT` | 1000ms | New connection acceptance |
| `CONNECTION_TIMEOUT` | 30000ms | Client inactivity timeout |
| `HANDLER_TIMEOUT` | 4000ms | Message processing timeout |
| `SEND_TIMEOUT` | 3000ms | Socket send operation |
| `RECV_TIMEOUT` | 5000ms | Socket receive operation |
| `CALL_TIMEOUT` | 5000ms | Synchronous gen_server calls |
| `SHUTDOWN_TIMEOUT` | 10000ms | Graceful shutdown |

## Usage

### Starting the Application

Using Rebar3 shell:

```bash
rebar3 shell
```

The application will automatically start and begin listening on the configured port.

### Programmatic Start

```erlang
application:ensure_all_started(socket_acceptor).
```

### Connecting a Client

```bash
telnet localhost 8583
```

Or using Erlang:

```erlang
{ok, Socket} = gen_tcp:connect("localhost", 8583, [binary, {packet, 2}]).
gen_tcp:send(Socket, <<"Hello, Server!">>).
```

## Development

### Running Tests

Execute all tests:

```bash
rebar3 test
```

Unit tests only:

```bash
rebar3 unit
```

Integration tests only:

```bash
rebar3 integration
```

### Code Formatting

Verify code formatting:

```bash
rebar3 format --verify
```

Apply formatting:

```bash
rebar3 format
```

### Linting

Run Elvis linter:

```bash
rebar3 lint
```

### Dialyzer

Run static analysis:

```bash
rebar3 dialyzer
```

### Code Coverage

Generate coverage report:

```bash
rebar3 cover
```

## Project Structure

```
socket_acceptor/
├── src/                          # Source files
│   ├── socket_app.erl           # Application callback
│   ├── socket_sup.erl           # Top-level supervisor
│   ├── socket_listener.erl      # Connection acceptor
│   ├── socket_listener_sup.erl  # Listener supervisor
│   ├── socket_acceptor_sup.erl  # Connection supervisor
│   ├── socket_connection.erl    # Connection handler
│   └── socket_acceptor.app.src  # Application metadata
├── include/                      # Header files
│   └── socket.hrl               # Common definitions
├── test/                         # Test suites
│   ├── unit/                    # Unit tests
│   └── integration/             # Integration tests
├── configs/                      # Configuration files
│   ├── sys.config               # System configuration
│   └── vm.config                # VM arguments
├── rebar.config                  # Build configuration
└── README.md                     # This file
```

## Building a Release

Generate a production release:

```bash
rebar3 release
```

Start the release:

```bash
_build/default/rel/socket_acceptor/bin/socket_acceptor foreground
```

## Performance Characteristics

- **Non-blocking acceptance**: Uses asynchronous accept to avoid blocking on new connections
- **One process per connection**: Isolated failure domains
- **Flow control**: Active-once mode prevents mailbox flooding
- **Configurable backlog**: Supports up to 2048 pending connections by default
- **Optimized buffers**: 128KB send/receive buffers for high throughput

## License

Apache License 2.0

## Contributing

1. Fork the repository
2. Create a feature branch
3. Ensure code passes all tests and linting
4. Submit a pull request

## Support

For issues and questions, please open an issue in the repository.
