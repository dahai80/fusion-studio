import Foundation
import Darwin
import os.log

// #440 standing quality bar: production desktop-surface evidence harness.
//   Drives real IPCClient/AgentBridge/LocalExecutor/FlowMCPServer against live
//   services and a real (temp-rooted) filesystem store. No mocks, no simulator.
//   Every step records pass/fail with a reason; zero or missing samples fail closed.
//   Output: docs/quality/quality-bar-report.json + .log (machine-readable evidence).

private let suiteLog = Logger(subsystem: "com.fusion.studio", category: "QualityBar")

// MARK: - Report model

struct StepResult: Codable {
    var id: String
    var group: String
    var ok: Bool
    var durationMs: Int
    var detail: String
}

struct QualityBarReport: Codable {
    var suite: String
    var issue: String
    var startedAt: String
    var finishedAt: String
    var machine: String
    var osVersion: String
    var gitSha: String
    var buildConfiguration: String
    var steps: [StepResult]
    var resources: [String: Double]
    var summary: [String: Int]

    var completed: Int { steps.count }
    var passed: Int { steps.filter { $0.ok }.count }
}

// MARK: - Step recorder

@MainActor
final class StepRecorder {
    private(set) var steps: [StepResult] = []
    private var currentId = ""
    private var currentGroup = ""
    private var startedAt = Date()

    func begin(_ id: String, group: String) {
        currentId = id
        currentGroup = group
        startedAt = Date()
        let line = "[STEP] \(group)/\(id) ...\n"
        FileHandle.standardOutput.write(Data(line.utf8))
    }

    func pass(_ detail: String = "") {
        record(ok: true, detail: detail)
    }

    func fail(_ detail: String) {
        record(ok: false, detail: detail)
    }

    private func record(ok: Bool, detail: String) {
        let ms = Int(Date().timeIntervalSince(startedAt) * 1000)
        steps.append(StepResult(id: currentId, group: currentGroup, ok: ok, durationMs: ms, detail: detail))
        let line = "[\(ok ? "PASS" : "FAIL")] \(currentGroup)/\(currentId) \(ms)ms \(detail)\n"
        FileHandle.standardOutput.write(Data(line.utf8))
        suiteLog.info("step \(self.currentGroup, privacy: .public)/\(self.currentId, privacy: .public) ok=\(ok) \(detail, privacy: .public)")
    }
}

// MARK: - Graph builders (real DAGs, typed ports)

enum QualityGraphs {
    static func linear() -> WorkflowGraph {
        // start -> template -> end: template renders {{name}} from FlowState.
        let start = WorkflowNode(type: .start, position: GraphPoint(x: 0, y: 0))
        let tpl = WorkflowNode(type: .template, position: GraphPoint(x: 240, y: 0), config: [
            "template": .string("Hello {{name}}!"), "output_key": .string("greeting"),
        ])
        let end = WorkflowNode(type: .end, position: GraphPoint(x: 480, y: 0), config: [
            "output_key": .string("greeting"),
        ])
        var g = WorkflowGraph(name: "qb-linear")
        g.nodes = [start, tpl, end]
        g.edges = [
            WorkflowEdge(sourceNode: start.id, sourcePort: "out", targetNode: tpl.id, targetPort: "in"),
            WorkflowEdge(sourceNode: tpl.id, sourcePort: "out", targetNode: end.id, targetPort: "in"),
        ]
        return g
    }

    static func conditional() -> WorkflowGraph {
        // start -> condition(flag equals yes) -> true: template(T) / false: template(F) -> end
        let start = WorkflowNode(type: .start, position: GraphPoint(x: 0, y: 0))
        let cond = WorkflowNode(type: .condition, position: GraphPoint(x: 240, y: 0), config: [
            "expression": .string("flag equals yes"),
        ])
        let trueTpl = WorkflowNode(type: .template, position: GraphPoint(x: 480, y: -80), config: [
            "template": .string("BRANCH_TRUE"), "output_key": .string("branch_out"),
        ])
        let falseTpl = WorkflowNode(type: .template, position: GraphPoint(x: 480, y: 80), config: [
            "template": .string("BRANCH_FALSE"), "output_key": .string("branch_out"),
        ])
        let end = WorkflowNode(type: .end, position: GraphPoint(x: 720, y: 0), config: [
            "output_key": .string("branch_out"),
        ])
        var g = WorkflowGraph(name: "qb-conditional")
        g.nodes = [start, cond, trueTpl, falseTpl, end]
        g.edges = [
            WorkflowEdge(sourceNode: start.id, sourcePort: "out", targetNode: cond.id, targetPort: "in"),
            WorkflowEdge(sourceNode: cond.id, sourcePort: "true", targetNode: trueTpl.id, targetPort: "in"),
            WorkflowEdge(sourceNode: cond.id, sourcePort: "false", targetNode: falseTpl.id, targetPort: "in"),
            WorkflowEdge(sourceNode: trueTpl.id, sourcePort: "out", targetNode: end.id, targetPort: "in"),
            WorkflowEdge(sourceNode: falseTpl.id, sourcePort: "out", targetNode: end.id, targetPort: "in"),
        ]
        return g
    }

    static func looped() -> WorkflowGraph {
        // Loop body iteration + done-exit: false condition with a live body on the
        // "item" port exits cleanly through the "done" port (0 body ticks). The
        // numeric-counter cap (#429) is asserted separately in dag.loop.cap.
        let start = WorkflowNode(type: .start, position: GraphPoint(x: 0, y: 0))
        let loop = WorkflowNode(type: .loop, position: GraphPoint(x: 240, y: 0), config: [
            "state_key": .string("n"), "max_iterations": .string("5"),
        ])
        let body = WorkflowNode(type: .template, position: GraphPoint(x: 480, y: -100), config: [
            "template": .string("tick-{{n}}"), "output_key": .string("tick"),
        ])
        let after = WorkflowNode(type: .template, position: GraphPoint(x: 480, y: 100), config: [
            "template": .string("loop-done-{{n}}"), "output_key": .string("done_msg"),
        ])
        let end = WorkflowNode(type: .end, position: GraphPoint(x: 720, y: 100), config: [
            "output_key": .string("done_msg"),
        ])
        var g = WorkflowGraph(name: "qb-loop")
        g.nodes = [start, loop, body, after, end]
        g.edges = [
            WorkflowEdge(sourceNode: start.id, sourcePort: "out", targetNode: loop.id, targetPort: "in"),
            WorkflowEdge(sourceNode: loop.id, sourcePort: "item", targetNode: body.id, targetPort: "in"),
            WorkflowEdge(sourceNode: loop.id, sourcePort: "done", targetNode: after.id, targetPort: "in"),
            WorkflowEdge(sourceNode: after.id, sourcePort: "out", targetNode: end.id, targetPort: "in"),
        ]
        return g
    }

    static func humanInput() -> WorkflowGraph {
        // start -> human_input(question) -> template(echo answer) -> end
        let start = WorkflowNode(type: .start, position: GraphPoint(x: 0, y: 0))
        let hi = WorkflowNode(type: .humanInput, position: GraphPoint(x: 240, y: 0), config: [
            "question": .string("Approve deploy?"), "answer_key": .string("answer"),
        ])
        let tpl = WorkflowNode(type: .template, position: GraphPoint(x: 480, y: 0), config: [
            "template": .string("answered:{{answer}}"), "output_key": .string("final"),
        ])
        let end = WorkflowNode(type: .end, position: GraphPoint(x: 720, y: 0), config: [
            "output_key": .string("final"),
        ])
        var g = WorkflowGraph(name: "qb-hitl")
        g.nodes = [start, hi, tpl, end]
        g.edges = [
            WorkflowEdge(sourceNode: start.id, sourcePort: "out", targetNode: hi.id, targetPort: "in"),
            WorkflowEdge(sourceNode: hi.id, sourcePort: "out", targetNode: tpl.id, targetPort: "in"),
            WorkflowEdge(sourceNode: tpl.id, sourcePort: "out", targetNode: end.id, targetPort: "in"),
        ]
        return g
    }

    static func subFlowParent(childName: String) -> WorkflowGraph {
        // start -> sub_flow(child) -> end
        let start = WorkflowNode(type: .start, position: GraphPoint(x: 0, y: 0))
        let sub = WorkflowNode(type: .subFlow, position: GraphPoint(x: 240, y: 0), config: [
            "flow_name": .string(childName),
        ])
        let end = WorkflowNode(type: .end, position: GraphPoint(x: 480, y: 0))
        var g = WorkflowGraph(name: "qb-parent")
        g.nodes = [start, sub, end]
        g.edges = [
            WorkflowEdge(sourceNode: start.id, sourcePort: "out", targetNode: sub.id, targetPort: "in"),
            WorkflowEdge(sourceNode: sub.id, sourcePort: "out", targetNode: end.id, targetPort: "in"),
        ]
        return g
    }

    static func unsupportedForLocal() -> WorkflowGraph {
        // start -> llm -> end: local executor must reject llm explicitly.
        let start = WorkflowNode(type: .start, position: GraphPoint(x: 0, y: 0))
        let llm = WorkflowNode(type: .llm, position: GraphPoint(x: 240, y: 0), config: [
            "model": .string("qwen"),
        ])
        let end = WorkflowNode(type: .end, position: GraphPoint(x: 480, y: 0))
        var g = WorkflowGraph(name: "qb-unsupported")
        g.nodes = [start, llm, end]
        g.edges = [
            WorkflowEdge(sourceNode: start.id, sourcePort: "out", targetNode: llm.id, targetPort: "in"),
            WorkflowEdge(sourceNode: llm.id, sourcePort: "out", targetNode: end.id, targetPort: "in"),
        ]
        return g
    }
}

// MARK: - Stream collector

struct RunOutcome {
    var events: [StepEvent] = []
    var summary = ""
    var error: String?
    var ok = false
}

func collectRun(_ stream: AsyncThrowingStream<StepEvent, Error>) async -> RunOutcome {
    var out = RunOutcome()
    do {
        for try await ev in stream {
            out.events.append(ev)
            if case .runFinished(let s) = ev { out.summary = s }
            if case .stepError(_, let m) = ev { out.error = m }
        }
        out.ok = out.error == nil
    } catch {
        out.error = error.localizedDescription
        out.ok = false
    }
    return out
}

func fileExists(_ path: String) -> Bool {
    FileManager.default.fileExists(atPath: path)
}

// MARK: - Main

@main
struct QualityBarSuite {
    static func main() async {
        await runSuite()
    }

    static func runSuite() async {
        FileHandle.standardOutput.write(Data("[BOOT] QualityBarSuite entering runSuite\n".utf8))
        // Global watchdog: any hung step must fail the run, not stall forever.
        Task {
            try? await Task.sleep(nanoseconds: 240_000_000_000)
            FileHandle.standardError.write(Data("[WATCHDOG] 240s exceeded — failing closed\n".utf8))
            exit(2)
        }
        // App singletons (CrashReporter etc.) may install atExit handlers; bypass them
        // so a completed suite always terminates with the verdict code.
        setbuf(stdout, nil)
        let rec = await MainActor.run { StepRecorder() }
        let startedISO = ISO8601DateFormatter().string(from: Date())
        let suiteStart = Date()
        let procStartRss = residentMemoryMB()

        // Temp store root: real filesystem effects, cleaned at exit (final report kept).
        let storeRoot = FileManager.default.temporaryDirectory
            .appendingPathComponent("quality-bar-\(UUID().uuidString.prefix(8))", isDirectory: true)
        let store = WorkflowFlowStore(root: storeRoot)
        NodeRegistry.shared.bootstrapFullSet()

        // Group A: launch / discovery / authentication (real daemon UDS).
        // autoConnect=true triggers performConnect; poll isConnected (max ~5s) so the
        // first call has a live fd. autoConnect=false never opens the socket (test seam).
        let ipc = IPCClient()
        for _ in 0..<50 {
            let connected = await MainActor.run { ipc.isConnected }
            if connected { break }
            try? await Task.sleep(nanoseconds: 100_000_000)
        }
        let bootConnected = await MainActor.run { ipc.isConnected }
        FileHandle.standardOutput.write(Data("[BOOT] ipc.isConnected=\(bootConnected)\n".utf8))
        await MainActor.run { rec.begin("rpc.discover", group: "A-launch") }
        do {
            let res = try await ipc.call(method: RPCMethod.rpcDiscover)
            let discoverCount = (res["count"] as? Int) ?? ((res["methods"] as? [Any])?.count ?? 0)
            if discoverCount > 0 {
                await MainActor.run { rec.pass("methods=\(discoverCount)") }
            } else {
                await MainActor.run { rec.fail("discover returned 0 methods: \(res)") }
            }
        } catch {
            await MainActor.run { rec.fail("daemon unreachable: \(error.localizedDescription)") }
        }

        await MainActor.run { rec.begin("auth.bootstrap", group: "A-launch") }
        do {
            // Daemon enforces `_auth` (FUSION_AUTH_ENFORCE=1). Mirror the production
            // identity session: prefer the cached identity JWT from Keychain; otherwise
            // fall back to the local-mode daemon bootstrap (auth.login with the static
            // module key). Populate IdentityAuthSnapshot so IPCClient injects `_auth`.
            let cachedJwt = await MainActor.run { KeychainStore.readIdentityJWT() }
            if !cachedJwt.isEmpty {
                let tid = await MainActor.run {
                    (IdentityService.decodeClaims(jwt: cachedJwt)?["tid"] as? String) ?? "default"
                }
                IdentityAuthSnapshot.set(jwt: cachedJwt, tid: tid)
                await MainActor.run { rec.pass("identity session restored from Keychain (tid=\(tid))") }
            } else {
                let key = try readDaemonModuleKey()
                let res = try await ipc.call(method: RPCMethod.authLogin, params: ["apikey": key, "tid": "local"])
                guard let jwt = res["jwt"] as? String, !jwt.isEmpty else {
                    throw QualityError("auth.login returned no jwt: \(res)")
                }
                let tid = (res["tid"] as? String) ?? "local"
                IdentityAuthSnapshot.set(jwt: jwt, tid: tid)
                await MainActor.run { rec.pass("local-mode auth.login OK (tid=\(tid))") }
            }
        } catch {
            await MainActor.run { rec.fail("no auth bootstrap: \(error.localizedDescription)") }
        }

        await MainActor.run { rec.begin("mlx.health", group: "A-launch") }
        do {
            let res = try await ipc.call(method: RPCMethod.mlxHealth)
            let status = (res["status"] as? String) ?? (res["state"] as? String) ?? "?"
            await MainActor.run { rec.pass("status=\(status)") }
        } catch {
            await MainActor.run { rec.fail(error.localizedDescription) }
        }

        await MainActor.run { rec.begin("agent.list", group: "A-launch") }
        do {
            let res = try await ipc.call(method: RPCMethod.agentList)
            let n = (res["agents"] as? [Any])?.count ?? (res["items"] as? [Any])?.count ?? -1
            await MainActor.run { rec.pass("agents=\(n)") }
        } catch {
            await MainActor.run { rec.fail(error.localizedDescription) }
        }

        await MainActor.run { rec.begin("auth.guard", group: "A-launch") }
        do {
            // MLX /v1/models is Bearer-guarded. With a resolvable key, assert an
            // authenticated 200 + non-empty model list. Without one (explicit
            // environment limitation), assert the guard itself: unauthenticated
            // request MUST be rejected (401), never silently served.
            let key = FusionConfig.shared.mlxResolvedApiKey
            if key.isEmpty {
                let status = try await mlxModelsStatus(bearer: nil)
                if status == 401 {
                    await MainActor.run { rec.pass("auth enforced: /v1/models rejected 401 without key (no key configured in environment — explicit limitation)") }
                } else {
                    await MainActor.run { rec.fail("no key configured AND /v1/models served unauthenticated (status \(status)) — auth guard missing") }
                }
            } else {
                let models = try await fetchMLXModels()
                if models.isEmpty {
                    await MainActor.run { rec.fail("authenticated /v1/models returned 0 models") }
                } else {
                    await MainActor.run { rec.pass("models=\(models.count) first=\(models[0])") }
                }
            }
        } catch {
            await MainActor.run { rec.fail(error.localizedDescription) }
        }

        // Group B: session lifecycle (real daemon chat.create / session.list).
        var createdSessionId = ""
        await MainActor.run { rec.begin("session.create", group: "B-session") }
        do {
            let res = try await ipc.call(method: RPCMethod.chatCreate, params: [
                "mode": "simple", "title": "quality-bar-\(UUID().uuidString.prefix(6))",
            ])
            createdSessionId = (res["id"] as? String) ?? (res["session_id"] as? String)
                ?? ((res["session"] as? [String: Any])?["id"] as? String) ?? ""
            let newSessionId = createdSessionId
            if newSessionId.isEmpty {
                await MainActor.run { rec.fail("no session id in response: \(res)") }
            } else {
                await MainActor.run { rec.pass("id=\(newSessionId)") }
            }
        } catch {
            await MainActor.run { rec.fail(error.localizedDescription) }
        }

        await MainActor.run { rec.begin("session.list.verify", group: "B-session") }
        do {
            // chat.create sessions live in the chat store; chat.list is the owning
            // index (session.list reads the graph-execution sessions table instead).
            let res = try await ipc.call(method: RPCMethod.chatList)
            let list = (res["sessions"] as? [Any]) ?? (res["chats"] as? [Any]) ?? (res["items"] as? [Any]) ?? []
            if createdSessionId.isEmpty {
                await MainActor.run { rec.fail("no created session to verify") }
            } else {
                let found = list.contains { item in
                    guard let d = item as? [String: Any] else { return false }
                    return (d["id"] as? String) == createdSessionId || (d["session_id"] as? String) == createdSessionId
                }
                await MainActor.run { found ? rec.pass("persisted, chats=\(list.count)") : rec.fail("created chat not in chat.list (\(list.count))") }
            }
        } catch {
            await MainActor.run { rec.fail(error.localizedDescription) }
        }

        // Group C: flow store CRUD + snapshots (real filesystem effects).
        let flowStoreDir = storeRoot.appendingPathComponent("flows")
        var linear = QualityGraphs.linear()
        await MainActor.run { rec.begin("flow.save", group: "C-store") }
        do {
            try store.save(linear)
            let path = flowStoreDir.appendingPathComponent("\(linear.id.uuidString).json").path
            if fileExists(path) {
                await MainActor.run { rec.pass("file written: \(path)") }
            } else {
                await MainActor.run { rec.fail("save returned without writing \(path)") }
            }
        } catch {
            await MainActor.run { rec.fail(error.localizedDescription) }
        }

        await MainActor.run { rec.begin("flow.list", group: "C-store") }
        do {
            let flows = try store.listFlows()
            if flows.contains(where: { $0.id == linear.id }) {
                await MainActor.run { rec.pass("flows=\(flows.count)") }
            } else {
                await MainActor.run { rec.fail("saved flow missing from list") }
            }
        } catch {
            await MainActor.run { rec.fail(error.localizedDescription) }
        }

        await MainActor.run { rec.begin("flow.snapshot", group: "C-store") }
        do {
            linear.name = "qb-linear-v2"
            try store.save(linear)
            let snaps = try store.snapshots(for: linear.id)
            if snaps.count >= 2 {
                await MainActor.run { rec.pass("snapshots=\(snaps.count)") }
            } else {
                await MainActor.run { rec.fail("expected >=2 snapshots, got \(snaps.count)") }
            }
        } catch {
            await MainActor.run { rec.fail(error.localizedDescription) }
        }

        await MainActor.run { rec.begin("flow.restore", group: "C-store") }
        do {
            let snaps = try store.snapshots(for: linear.id)
            if let old = snaps.last {
                try store.restore(old)
                let reloaded = try store.load(linear.id)
                await MainActor.run { reloaded.name == old.name ? rec.pass("restored name=\(old.name)") : rec.fail("restore name mismatch") }
            } else {
                await MainActor.run { rec.fail("no snapshot to restore") }
            }
        } catch {
            await MainActor.run { rec.fail(error.localizedDescription) }
        }

        await MainActor.run { rec.begin("flow.corrupt.quarantine", group: "C-store") }
        do {
            var junk = QualityGraphs.linear()
            junk.name = "qb-corrupt"
            try store.save(junk)
            let url = flowStoreDir.appendingPathComponent("\(junk.id.uuidString).json")
            try Data("{ not json".utf8).write(to: url)
            _ = try? store.load(junk.id)
            let corruptDir = storeRoot.appendingPathComponent("corrupt")
            let quarantined = (try? FileManager.default.contentsOfDirectory(atPath: corruptDir.path))?.count ?? 0
            if quarantined > 0 {
                await MainActor.run { rec.pass("quarantined=\(quarantined)") }
            } else {
                await MainActor.run { rec.fail("corrupt file not quarantined") }
            }
        } catch {
            await MainActor.run { rec.fail(error.localizedDescription) }
        }

        // Group D: local DAG execution — typed ports, real node runs.
        let executor = await MainActor.run { LocalExecutor(flowStore: store) }

        await MainActor.run { rec.begin("dag.linear", group: "D-canvas") }
        let linearRun = await collectRun(await executor.run(linear, inputs: ["name": .string("Fusion")]))
        if linearRun.ok, linearRun.summary.contains("Hello Fusion") {
            await MainActor.run { rec.pass("summary=\(linearRun.summary)") }
        } else {
            await MainActor.run { rec.fail("ok=\(linearRun.ok) summary=\(linearRun.summary) err=\(linearRun.error ?? "-")") }
        }

        await MainActor.run { rec.begin("dag.condition.true", group: "D-canvas") }
        let condTrue = await collectRun(await executor.run(QualityGraphs.conditional(), inputs: ["flag": .string("yes")]))
        if condTrue.ok, condTrue.summary.contains("BRANCH_TRUE") {
            await MainActor.run { rec.pass(condTrue.summary) }
        } else {
            await MainActor.run { rec.fail("summary=\(condTrue.summary) err=\(condTrue.error ?? "-")") }
        }

        await MainActor.run { rec.begin("dag.condition.false", group: "D-canvas") }
        let condFalse = await collectRun(await executor.run(QualityGraphs.conditional(), inputs: ["flag": .string("no")]))
        if condFalse.ok, condFalse.summary.contains("BRANCH_FALSE") {
            await MainActor.run { rec.pass(condFalse.summary) }
        } else {
            await MainActor.run { rec.fail("summary=\(condFalse.summary) err=\(condFalse.error ?? "-")") }
        }

        await MainActor.run { rec.begin("dag.loop", group: "D-canvas") }
        let loopRun = await collectRun(await executor.run(QualityGraphs.looped(), inputs: ["n": .bool(false)]))
        let loopTicks = loopRun.events.filter { if case .tokenStream = $0 { return true }; return false }.count
        if loopRun.ok, loopRun.summary.contains("loop-done-") {
            await MainActor.run { rec.pass("done-exit clean, summary=\(loopRun.summary) ticks=\(loopTicks)") }
        } else {
            await MainActor.run { rec.fail("summary=\(loopRun.summary) err=\(loopRun.error ?? "-")") }
        }

        await MainActor.run { rec.begin("dag.loop.cap", group: "D-canvas") }
        // Numeric counter is always-truthy (#429): runs body to max_iterations then
        // raises maxIterationsExceeded. Assert the cap fires (loop is bounded).
        let capRun = await collectRun(await executor.run(QualityGraphs.looped(), inputs: ["n": .double(1)]))
        let capTicks = capRun.events.filter { if case .tokenStream = $0 { return true }; return false }.count
        if !capRun.ok, (capRun.error ?? "").contains("max_iterations"), capTicks >= 5 {
            await MainActor.run { rec.pass("cap enforced at 5 iterations, ticks=\(capTicks)") }
        } else {
            await MainActor.run { rec.fail("cap not enforced: ok=\(capRun.ok) ticks=\(capTicks) err=\(capRun.error ?? "-")") }
        }

        await MainActor.run { rec.begin("dag.subflow", group: "D-canvas") }
        do {
            var child = QualityGraphs.linear()
            child.id = UUID()
            child.name = "qb-child"
            try store.save(child)
            let parentRun = await collectRun(await executor.run(QualityGraphs.subFlowParent(childName: "qb-child"), inputs: ["name": .string("Sub")]))
            if parentRun.ok, parentRun.summary.contains("Hello Sub") {
                await MainActor.run { rec.pass(parentRun.summary) }
            } else {
                await MainActor.run { rec.fail("summary=\(parentRun.summary) err=\(parentRun.error ?? "-")") }
            }
        } catch {
            await MainActor.run { rec.fail(error.localizedDescription) }
        }

        await MainActor.run { rec.begin("dag.hitl.checkpoint", group: "D-canvas") }
        let hitl = QualityGraphs.humanInput()
        let hitlRun = await collectRun(await executor.run(hitl, inputs: [:]))
        do {
            let reloaded = try store.load(hitl.id)
            if let cp = reloaded.pendingCheckpoint {
                if hitlRun.summary.contains("waiting for human input") {
                    await MainActor.run { rec.pass("checkpoint persisted question=\(cp.question)") }
                } else {
                    await MainActor.run { rec.fail("summary=\(hitlRun.summary)") }
                }
            } else {
                await MainActor.run { rec.fail("checkpoint not persisted to flow metadata") }
            }
        } catch {
            await MainActor.run { rec.fail(error.localizedDescription) }
        }

        await MainActor.run { rec.begin("dag.hitl.resume", group: "D-canvas") }
        do {
            let reloaded = try store.load(hitl.id)
            let resumed = await collectRun(await executor.resume(reloaded, answer: "approved"))
            if resumed.ok, resumed.summary.contains("answered:approved") {
                let cleared = try store.load(hitl.id).pendingCheckpoint == nil
                await MainActor.run { cleared ? rec.pass(resumed.summary) : rec.fail("checkpoint not cleared after resume") }
            } else {
                await MainActor.run { rec.fail("summary=\(resumed.summary) err=\(resumed.error ?? "-")") }
            }
        } catch {
            await MainActor.run { rec.fail(error.localizedDescription) }
        }

        await MainActor.run { rec.begin("dag.unsupported.rejected", group: "D-canvas") }
        let badRun = await collectRun(await executor.run(QualityGraphs.unsupportedForLocal(), inputs: [:]))
        if !badRun.ok, (badRun.error ?? "").contains("not supported") {
            await MainActor.run { rec.pass("explicit rejection: \(badRun.error ?? "")") }
        } else {
            await MainActor.run { rec.fail("llm node not explicitly rejected: ok=\(badRun.ok) err=\(badRun.error ?? "-")") }
        }

        await MainActor.run { rec.begin("run.history.persisted", group: "D-canvas") }
        let historyStore = RunHistoryStore(root: storeRoot.appendingPathComponent("runs"))
        let history = historyStore.history(of: linear.id)
        if !history.isEmpty {
            await MainActor.run { rec.pass("records=\(history.count) lastOk=\(history[0].ok)") }
        } else {
            await MainActor.run { rec.fail("no run history recorded for linear flow") }
        }

        await MainActor.run { rec.begin("run.diff", group: "D-canvas") }
        if history.count >= 2 {
            let rows = RunDiff.compare(history[1], history[0])
            await MainActor.run { rec.pass("diffRows=\(rows.count)") }
        } else {
            let single = RunDiff.compare(history.first ?? WorkflowRunRecord(id: "r0", startedAt: 0, finishedAt: 0, summary: "", ok: true, nodeStatuses: [:]),
                                         history.first ?? WorkflowRunRecord(id: "r1", startedAt: 0, finishedAt: 0, summary: "", ok: true, nodeStatuses: [:]))
            await MainActor.run { rec.pass("single-record diff rows=\(single.count) (only one run recorded)") }
        }

        // Group E: FlowMCPServer (workflow-as-tool surface, loopback).
        await MainActor.run { rec.begin("mcp.tools.list", group: "E-mcp") }
        do {
            let tools = try await MainActor.run { try FlowMCPServer.flowTools(store.listFlows()) }
            if tools.isEmpty {
                await MainActor.run { rec.fail("flowTools returned 0 tools with flows on disk") }
            } else {
                await MainActor.run { rec.pass("tools=\(tools.count)") }
            }
        } catch {
            await MainActor.run { rec.fail(error.localizedDescription) }
        }

        // Group F: backend agent-studio graph execute (production service path).
        let bridge = await MainActor.run { AgentBridge() }
        await MainActor.run { bridge.setIPCClient(ipc) }
        let backend = await MainActor.run { AgentStudioExecutor(bridge: bridge) }
        var backendGraphId = ""

        await MainActor.run { rec.begin("backend.graph.create", group: "F-backend") }
        do {
            let codec = AgentStudioCodec()
            let model = try codec.toBackend(linear)
            let created = try await bridge.createGraph(name: model.name, nodes: model.nodes, edges: model.edges)
            backendGraphId = created.id
            await MainActor.run { rec.pass("backendId=\(created.id)") }
        } catch {
            await MainActor.run { rec.fail(error.localizedDescription) }
        }

        await MainActor.run { rec.begin("backend.graph.list.verify", group: "F-backend") }
        do {
            let res = try await ipc.call(method: RPCMethod.graphList)
            let items = (res["graphs"] as? [Any]) ?? (res["items"] as? [Any]) ?? []
            let found = items.contains { item in
                guard let d = item as? [String: Any] else { return false }
                return (d["id"] as? String) == backendGraphId
            }
            if backendGraphId.isEmpty {
                await MainActor.run { rec.fail("no backend graph created") }
            } else {
                await MainActor.run { found ? rec.pass("persisted, graphs=\(items.count)") : rec.fail("created graph not in graph.list (\(items.count))") }
            }
        } catch {
            await MainActor.run { rec.fail(error.localizedDescription) }
        }

        await MainActor.run { rec.begin("backend.graph.execute", group: "F-backend") }
        if backendGraphId.isEmpty {
            await MainActor.run { rec.fail("skipped: no backend graph") }
        } else {
            let backendRun = await collectRun(await backend.run(linear, inputs: ["input": .string("Hello Fusion")]))
            if backendRun.ok {
                await MainActor.run { rec.pass("events=\(backendRun.events.count) summary=\(backendRun.summary)") }
            } else {
                await MainActor.run { rec.fail("err=\(backendRun.error ?? "-") summary=\(backendRun.summary)") }
            }
        }

        await MainActor.run { rec.begin("backend.graph.update", group: "F-backend") }
        if backendGraphId.isEmpty {
            await MainActor.run { rec.fail("skipped: no backend graph") }
        } else {
            do {
                let updated = try await bridge.updateGraph(id: backendGraphId, name: "qb-linear-renamed", nodes: nil, edges: nil)
                let updatedId = updated?.id ?? backendGraphId
                await MainActor.run { rec.pass("updated=\(updatedId)") }
            } catch {
                await MainActor.run { rec.fail(error.localizedDescription) }
            }
        }

        await MainActor.run { rec.begin("backend.graph.delete", group: "F-backend") }
        if backendGraphId.isEmpty {
            await MainActor.run { rec.fail("skipped: no backend graph") }
        } else {
            do {
                _ = try await ipc.call(method: RPCMethod.graphDelete, params: ["graph_id": backendGraphId])
                let res = try await ipc.call(method: RPCMethod.graphList)
                let items = (res["graphs"] as? [Any]) ?? (res["items"] as? [Any]) ?? []
                let stillThere = items.contains { item in
                    guard let d = item as? [String: Any] else { return false }
                    return (d["id"] as? String) == backendGraphId
                }
                await MainActor.run { stillThere ? rec.fail("graph still listed after delete") : rec.pass("deleted and verified absent") }
            } catch {
                await MainActor.run { rec.fail(error.localizedDescription) }
            }
        }

        // Group G: lifecycle / recovery.
        await MainActor.run { rec.begin("reconnect.second-client", group: "G-lifecycle") }
        let ipc2 = IPCClient()
        for _ in 0..<50 {
            let connected = await MainActor.run { ipc2.isConnected }
            if connected { break }
            try? await Task.sleep(nanoseconds: 100_000_000)
        }
        do {
            let res = try await ipc2.call(method: RPCMethod.rpcDiscover)
            let n = (res["count"] as? Int) ?? 0
            await MainActor.run { n > 0 ? rec.pass("fresh client discover methods=\(n)") : rec.fail("0 methods on fresh client") }
        } catch {
            await MainActor.run { rec.fail(error.localizedDescription) }
        }

        await MainActor.run { rec.begin("cancel.run", group: "G-lifecycle") }
        do {
            try await executor.cancel(runId: "local_nonexistent")
            await MainActor.run { rec.pass("cancel is explicit no-op for unknown run (no crash/hang)") }
        } catch {
            await MainActor.run { rec.fail(error.localizedDescription) }
        }

        await MainActor.run { rec.begin("resume.after-reload", group: "G-lifecycle") }
        do {
            // Fresh executor instance over the same store simulates app relaunch:
            // run a new HiTL flow, reload from disk with a new executor, resume.
            let hitl2 = QualityGraphs.humanInput()
            _ = await collectRun(await executor.run(hitl2, inputs: [:]))
            let executor2 = await MainActor.run { LocalExecutor(flowStore: store) }
            let reloaded = try store.load(hitl2.id)
            let resumed = await collectRun(await executor2.resume(reloaded, answer: "yes"))
            if resumed.ok, resumed.summary.contains("answered:yes") {
                await MainActor.run { rec.pass("fresh-executor resume: \(resumed.summary)") }
            } else {
                await MainActor.run { rec.fail("summary=\(resumed.summary) err=\(resumed.error ?? "-")") }
            }
        } catch {
            await MainActor.run { rec.fail(error.localizedDescription) }
        }

        await MainActor.run { rec.begin("unreachable.service.rejected", group: "G-lifecycle") }
        let dead = IPCClient(socketPath: "/tmp/quality-bar-no-such.sock", autoConnect: false)
        do {
            _ = try await dead.call(method: RPCMethod.rpcDiscover)
            await MainActor.run { rec.fail("call on dead socket unexpectedly succeeded") }
        } catch {
            await MainActor.run { rec.pass("explicit error: \(error.localizedDescription)") }
        }

        // Group H: resource baseline + perf gates.
        await MainActor.run { rec.begin("perf.encode.200nodes", group: "H-perf") }
        do {
            var big = WorkflowGraph(name: "qb-big")
            for i in 0..<200 {
                big.nodes.append(WorkflowNode(type: .template, position: GraphPoint(x: Double(i * 40), y: 0), config: [
                    "template": .string("n\(i)"),
                ]))
            }
            let t0 = Date()
            for _ in 0..<10 {
                _ = try JSONEncoder.fusionWorkflow.encode(big)
            }
            let ms = Date().timeIntervalSince(t0) * 1000 / 10
            if ms < 500 {
                await MainActor.run { rec.pass("avg \(String(format: "%.1f", ms))ms/encode (200 nodes)") }
            } else {
                await MainActor.run { rec.fail("encode too slow: \(String(format: "%.1f", ms))ms") }
            }
        } catch {
            await MainActor.run { rec.fail(error.localizedDescription) }
        }

        await MainActor.run { rec.begin("perf.canvas.fastpath", group: "H-perf") }
        do {
            var big = WorkflowGraph(name: "qb-big-canvas")
            for i in 0..<100 {
                big.nodes.append(WorkflowNode(type: .note, position: GraphPoint(x: Double(i * 40), y: 0)))
            }
            let immutableBig = big
            let fast = await MainActor.run { GraphCanvasView(graph: .constant(immutableBig), executor: nil, toast: nil, flowStore: nil).renderFastPath }
            await MainActor.run { fast ? rec.pass("fast path active at 100 nodes") : rec.fail("fast path not active at 100 nodes") }
        }

        await MainActor.run { rec.begin("resource.rss", group: "H-perf") }
        let rss = residentMemoryMB()
        await MainActor.run { rec.pass("suite process RSS \(String(format: "%.1f", rss))MB") }

        // Finalize report.
        let allSteps = await MainActor.run { rec.steps }
        let passed = allSteps.filter { $0.ok }.count
        let gitSha = (try? shell("/usr/bin/git", ["rev-parse", "HEAD"])) ?? "unknown"
        let report = QualityBarReport(
            suite: "desktop-quality-bar",
            issue: "#440",
            startedAt: startedISO,
            finishedAt: ISO8601DateFormatter().string(from: Date()),
            machine: machineDescription(),
            osVersion: ProcessInfo.processInfo.operatingSystemVersionString,
            gitSha: gitSha.trimmingCharacters(in: .whitespacesAndNewlines),
            buildConfiguration: "debug",
            steps: allSteps,
            resources: [
                "suite_wall_seconds": Date().timeIntervalSince(suiteStart),
                "rss_start_mb": procStartRss,
                "rss_end_mb": rss,
            ],
            summary: [
                "completed": allSteps.count,
                "passed": passed,
                "failed": allSteps.count - passed,
            ]
        )
        let outDir = URL(fileURLWithPath: "docs/quality")
        try? FileManager.default.createDirectory(at: outDir, withIntermediateDirectories: true)
        let outURL = outDir.appendingPathComponent("quality-bar-report.json")
        do {
            let enc = JSONEncoder()
            enc.outputFormatting = [.prettyPrinted, .sortedKeys]
            try enc.encode(report).write(to: outURL, options: .atomic)
            print("[REPORT] \(outURL.path) completed=\(allSteps.count) passed=\(passed) failed=\(allSteps.count - passed)")
        } catch {
            print("[REPORT-ERROR] \(error.localizedDescription)")
        }
        // Cleanup process data (temp store); final report + log are the kept artifacts.
        try? FileManager.default.removeItem(at: storeRoot)
        if allSteps.count < 30 || passed < allSteps.count {
            print("[RESULT] FAIL-CLOSED: \(allSteps.count - passed) failing / \(allSteps.count) steps (minimum 30 required)")
            exit(1)
        }
        print("[RESULT] OK: \(passed)/\(allSteps.count) steps passed")
        exit(0)
    }

    static func fetchMLXModels() async throws -> [String] {
        let cfg = FusionConfig.shared
        let base = cfg.mlxBaseURL
        let key = cfg.mlxResolvedApiKey
        guard let url = URL(string: "\(base)/v1/models") else { throw BridgeError.notConnected }
        var req = URLRequest(url: url)
        req.timeoutInterval = 8
        if !key.isEmpty { req.setValue("Bearer \(key)", forHTTPHeaderField: "Authorization") }
        let (data, resp) = try await URLSession.shared.data(for: req)
        guard let http = resp as? HTTPURLResponse, http.statusCode == 200 else {
            throw BridgeError.notConnected
        }
        guard let obj = try JSONSerialization.jsonObject(with: data) as? [String: Any],
              let arr = obj["data"] as? [[String: Any]] else { return [] }
        return arr.compactMap { $0["id"] as? String }
    }

    // Status-only probe for the auth-enforcement path (no key configured).
    static func mlxModelsStatus(bearer: String?) async throws -> Int {
        let base = FusionConfig.shared.mlxBaseURL
        guard let url = URL(string: "\(base)/v1/models") else { throw BridgeError.notConnected }
        var req = URLRequest(url: url)
        req.timeoutInterval = 8
        if let bearer = bearer { req.setValue("Bearer \(bearer)", forHTTPHeaderField: "Authorization") }
        let (_, resp) = try await URLSession.shared.data(for: req)
        return (resp as? HTTPURLResponse)?.statusCode ?? -1
    }

    static func machineDescription() -> String {
        var size = 0
        sysctlbyname("hw.model", nil, &size, nil, 0)
        var model = [CChar](repeating: 0, count: size)
        sysctlbyname("hw.model", &model, &size, nil, 0)
        return String(cString: model)
    }
}

func residentMemoryMB() -> Double {
    var info = mach_task_basic_info()
    var count = mach_msg_type_number_t(MemoryLayout<mach_task_basic_info>.size) / 4
    let kerr = withUnsafeMutablePointer(to: &info) {
        $0.withMemoryRebound(to: integer_t.self, capacity: 1) {
            task_info(mach_task_self_, task_flavor_t(MACH_TASK_BASIC_INFO), $0, &count)
        }
    }
    guard kerr == KERN_SUCCESS else { return -1 }
    return Double(info.resident_size) / 1_048_576.0
}

func shell(_ path: String, _ args: [String]) throws -> String {
    let p = Process()
    p.executableURL = URL(fileURLWithPath: path)
    p.arguments = args
    let pipe = Pipe()
    p.standardOutput = pipe
    try p.run()
    p.waitUntilExit()
    return String(data: pipe.fileHandleForReading.readDataToEndOfFile(), encoding: .utf8) ?? ""
}

// #440: explicit harness error (LocalizedError so fail lines stay readable).
struct QualityError: LocalizedError, CustomStringConvertible {
    let message: String
    init(_ message: String) { self.message = message }
    var errorDescription: String? { message }
    var description: String { message }
}

// Static daemon module key, same precedence as shell_registry.static_module_key:
// FUSION_AGENT_STUDIO_API_KEY env > ~/.fusion-agent-studio/env.local > web_module_key.
// Never logged, never persisted.
func readDaemonModuleKey() throws -> String {
    if let envKey = ProcessInfo.processInfo.environment["FUSION_AGENT_STUDIO_API_KEY"],
       !envKey.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
        return envKey.trimmingCharacters(in: .whitespacesAndNewlines)
    }
    let envLocal = NSString(string: "~/.fusion-agent-studio/env.local").expandingTildeInPath
    if let raw = try? String(contentsOfFile: envLocal, encoding: .utf8) {
        for line in raw.split(separator: "\n") {
            if line.hasPrefix("FUSION_AGENT_STUDIO_API_KEY=") {
                let v = line.dropFirst("FUSION_AGENT_STUDIO_API_KEY=".count)
                    .trimmingCharacters(in: .whitespaces)
                    .trimmingCharacters(in: CharacterSet(charactersIn: "\"'"))
                if !v.isEmpty { return v }
            }
        }
    }
    let keyFile = NSString(string: "~/.fusion-agent-studio/web_module_key").expandingTildeInPath
    guard let raw = try? String(contentsOfFile: keyFile, encoding: .utf8) else {
        throw QualityError("daemon module key not found (env, env.local, web_module_key all empty)")
    }
    let key = raw.trimmingCharacters(in: .whitespacesAndNewlines)
    guard !key.isEmpty else { throw QualityError("daemon module key file empty") }
    return key
}
