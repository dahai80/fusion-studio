---
doc_id: fusion-studio/quality-bar
product: fusion-studio
class: app
entry: guided-ui
doc_type: guide
title: { zh: "质量基线 (#440)", en: "Quality bar baseline (#440)" }
audience: engineer
status: draft
version: 0.1.68
updated: 2026-12-20
owner: "@dahai"
source_of_truth:
  - docs/quality/README.md
---

# Quality Bar Baseline (#440)

Standing evidence harness for issue #440 ("Standing quality bar: measurable win
conditions for the desktop surface"). It drives the real production code paths —
`IPCClient` over the live daemon UDS, `AgentBridge`/`AgentStudioExecutor` against
the backend graph service, `LocalGraphInterpreter`/`LocalExecutor` on the workflow
canvas, `WorkflowFlowStore` and `FlowMCPServer` on a real (temp-rooted) filesystem —
with no mocks and no simulator. Every step records pass/fail with a reason; a run
with zero or missing samples fails closed (exit 1).

## Run

```bash
swift build --target QualityBarSuite
./.build/debug/QualityBarSuite
```

Output:

- `docs/quality/quality-bar-report.json` — machine-readable result (overwritten per run)
- stdout step log (`[STEP]/[PASS]/[FAIL]` lines) — keep as the run log
- exit code: `0` = all steps passed, `1` = fail-closed (any failure or < 30 steps), `2` = watchdog (240s)

The harness needs the local daemon (`/tmp/fusion-studio.sock`, fusion-agent-studio)
running and `_auth` credentials resolvable (cached identity JWT in Keychain, or the
daemon static module key for local-mode `auth.login` bootstrap).

## Step groups → #440 win conditions

| Group | Steps | Win condition |
|-------|-------|---------------|
| A-launch | rpc.discover, auth.bootstrap, mlx.health, agent.list, auth.guard | (1) launch + (6) authentication |
| B-session | session.create, session.list.verify | (1) session creation + (2) real effects via owning service (`chat.list`) |
| C-store | flow.save/list/snapshot/restore/corrupt.quarantine | (2) real filesystem effects |
| D-canvas | dag.linear/condition.true/condition.false/loop/loop.cap/subflow/hitl.checkpoint/hitl.resume/unsupported.rejected, run.history.persisted, run.diff | (4) workflow correctness — typed ports, real DAG execution, loop + human-in-the-loop + failure paths |
| E-mcp | mcp.tools.list | (4) canvas tool surface |
| F-backend | backend.graph.create/list.verify/execute/update/delete | (2)(4) backend executor round-trip (create → list → execute → update → delete, each verified through the owning service) |
| G-lifecycle | reconnect.second-client, cancel.run, resume.after-reload, unreachable.service.rejected | (3) lifecycle reliability — reconnect, cancellation, relaunch-resume, explicit rejection |
| H-perf | perf.encode.200nodes, perf.canvas.fastpath, resource.rss | (5) resource baseline |

36 steps total in the current baseline; the suite self-cleans its temp store and
deletes nothing outside it.

## Baseline (2026-12-20, first report)

- Result: **36/36 passed**, exit 0 (`docs/quality/quality-bar-report.json`)
- Machine: Mac17,7 / host OS build Darwin 25.6.0 / debug build at master `5792f98`
- Explicit environment limitations recorded in the report:
  - MLX `/v1/models` has no API key configured in this environment; the step
    asserts the guard instead (unauthenticated request must be rejected 401).
    With a resolvable key the same step asserts a 200 + non-empty model list.
  - `session.list` covers graph-execution sessions, not chat sessions; chat
    persistence is verified through its owning index `chat.list` (win condition 2:
    check mutations through the owning service).
  - Loop nodes: numeric counters are always-truthy by design (#429) and enforce
    `max_iterations` with an explicit `maxIterationsExceeded` error; both the
    clean `done`-port exit and the cap are asserted.

## Adding steps

Append a `rec.begin/rec.pass/rec.fail` block in `runSuite()` (grouped, fail-closed)
and, for new graph shapes, a builder in `QualityGraphs`. Keep every assertion on
the owning service or filesystem — UI text alone is not evidence (#440 win
condition 2).
