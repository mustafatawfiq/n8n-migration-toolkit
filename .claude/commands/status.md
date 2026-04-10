Show the current migration progress.

Read `migration-state/manifest.json` and present a clear status report:

"Migration Status
=================
Phase: [current_phase]
Started: [started_at]
n8n Instance: [n8n_url] (v[version])

Workflow Progress:
[For each workflow in manifest:]
  [name] ([node_count] nodes)
    Discovery:   [checkmark or pending]
    Analysis:    [checkmark or pending]
    Credentials: [checkmark or pending]
    Translation: [checkmark or pending] ([n] of [total] subgraphs)
    Testing:     [checkmark or pending] ([passed]/[total] tests)
    Benchmarked: [checkmark or pending]

Integrations: [n] total ([ready] ready, [pending] pending, [mock] mocked)

Next step: [description of what comes next]"

If manifest.json does not exist, say: "No migration in progress. Type /start to begin."