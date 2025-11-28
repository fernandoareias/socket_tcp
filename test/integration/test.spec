%% Test suites to run
{suites, "test/integration", [
    socket_acceptor_SUITE,
    socket_connection_SUITE,
    supervisor_resilience_SUITE,
    stress_test_SUITE
]}.

%% Log directory
{logdir, "_build/test/logs"}.

%% Coverage
{cover, "test/cover.spec"}.

%% Test verbosity
{verbosity, 100}.
