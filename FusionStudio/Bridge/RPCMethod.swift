import Foundation

// F-I3: IPC RPC 方法名集中常量。全仓 call(method:) 引用此 enum, 编译期防拼写错误。
// 审计 0825 F-I3: 旧全裸字符串字面量, 拼错零编译期检查, 运行时 method-not-found 静默失败。
// 集中后上游重命名 method 客户端单点改, grep 不到的调用点不残留旧名。
// 与 F-A16 rpc.discover 运行时校验互补: 此处编译期防拼写, discover 防上游 schema 漂移。
enum RPCMethod {
    // MARK: - agent
    static let agentAddSkill = "agent.add_skill"
    static let agentArchive = "agent.archive"
    static let agentCancelTask = "agent.cancel_task"
    static let agentClone = "agent.clone"
    static let agentCodeLanguages = "agent.code_languages"
    static let agentConfigure = "agent.configure"
    static let agentCoworkAdd = "agent.cowork.add"
    static let agentCoworkCall = "agent.cowork.call"
    static let agentCoworkList = "agent.cowork.list"
    static let agentCoworkRemove = "agent.cowork.remove"
    static let agentCoworkStatus = "agent.cowork.status"
    static let agentCreate = "agent.create"
    static let agentDelete = "agent.delete"
    static let agentDeleteSkill = "agent.delete_skill"
    static let agentDiffReview = "agent.diff_review"
    static let agentExecute = "agent.execute"
    static let agentExecuteStream = "agent.execute_stream"
    static let agentGet = "agent.get"
    static let agentGetApiEndpoint = "agent.get_api_endpoint"
    static let agentGetSoul = "agent.get_soul"
    static let agentHistory = "agent.history"
    static let agentList = "agent.list"
    static let agentListSkills = "agent.list_skills"
    static let agentPublish = "agent.publish"
    static let agentSubmitCodeTask = "agent.submit_code_task"
    static let agentTaskStatus = "agent.task_status"
    static let agentTasks = "agent.tasks"
    static let agentUnpublish = "agent.unpublish"
    static let agentUpdate = "agent.update"
    static let agentUpdateSoul = "agent.update_soul"

    // MARK: - team
    // FUNC-7 (审计product-0906 P3): 删 14 死 wrapper 后孤儿常量 (teamFmpRegister/Send/Stats,
    //   teamPlazaBreakIn/Broadcast/Circuit/Create/Messages, teamSwarmDelegate/Escalate/Evaluate/
    //   Handoff/Register/Stats) — 0 grep refs。保留 3 live: teamOrchestrate/teamSwarmAgents/teamPlazaChannels。
    // M2: teamPlazaMessages/teamPlazaBreakIn 复活 (TeamBridge MessageStream + break_in, M2-4)。
    static let teamOrchestrate = "team.orchestrate"
    static let teamPlazaChannels = "team.plaza_channels"
    static let teamPlazaMessages = "team.plaza_messages"
    static let teamPlazaBreakIn = "team.plaza_break_in"
    static let teamSwarmAgents = "team.swarm_agents"
    static let teamHealth = "team.health"

    // MARK: - trainer
    static let trainerAdaptersDelete = "trainer.adapters.delete"
    static let trainerAdaptersList = "trainer.adapters.list"
    static let trainerDatasetsList = "trainer.datasets.list"
    static let trainerDatasetsPreview = "trainer.datasets.preview"
    static let trainerInfoFull = "trainer.info_full"
    static let trainerPresetsList = "trainer.presets.list"
    static let trainerRunsList = "trainer.runs.list"
    static let trainerRunsProgress = "trainer.runs.progress"
    static let trainerRunsStatusFull = "trainer.runs.status_full"
    static let trainerRunsStop = "trainer.runs.stop"
    static let trainerStartRlsl = "trainer.start_rlsl"
    static let trainerStartSft = "trainer.start_sft"

    // MARK: - chat
    static let chatBranch = "chat.branch"
    static let chatBranches = "chat.branches"
    static let chatCreate = "chat.create"
    static let chatDelete = "chat.delete"
    static let chatEdit = "chat.edit"
    static let chatGet = "chat.get"
    static let chatList = "chat.list"
    static let chatMessageTree = "chat.message_tree"
    static let chatSend = "chat.send"
    static let chatStream = "chat.stream"
    static let chatSwitchBranch = "chat.switch_branch"

    // MARK: - memory
    static let memoryAutoForget = "memory.auto_forget"
    static let memoryCount = "memory.count"
    static let memoryDelete = "memory.delete"
    static let memoryDeleteScope = "memory.delete_scope"
    static let memoryGet = "memory.get"
    static let memoryListRecent = "memory.list_recent"
    static let memoryRecall = "memory.recall"
    static let memoryRecallRelevant = "memory.recall_relevant"
    static let memoryStore = "memory.store"

    // MARK: - connector
    static let connectorConnect = "connector.connect"
    static let connectorCreate = "connector.create"
    static let connectorDelete = "connector.delete"
    static let connectorDisconnect = "connector.disconnect"
    static let connectorGet = "connector.get"
    static let connectorList = "connector.list"
    static let connectorTest = "connector.test"
    static let connectorUpdate = "connector.update"

    // MARK: - planner
    static let plannerApprovePlan = "planner.approve_plan"
    static let plannerCancelPlan = "planner.cancel_plan"
    static let plannerCreatePlan = "planner.create_plan"
    static let plannerExecutePlan = "planner.execute_plan"
    static let plannerExecuteStep = "planner.execute_step"
    static let plannerGetPlan = "planner.get_plan"
    static let plannerListPlans = "planner.list_plans"
    static let plannerRejectPlan = "planner.reject_plan"

    // MARK: - safety
    static let safetyAddPolicy = "safety.add_policy"
    static let safetyApprove = "safety.approve"
    static let safetyApproveAction = "safety.approve_action"
    static let safetyCheck = "safety.check"
    static let safetyEvaluateAction = "safety.evaluate_action"
    static let safetyGetPendingActions = "safety.get_pending_actions"
    static let safetyReject = "safety.reject"
    static let safetyRejectAction = "safety.reject_action"

    // MARK: - run_artifact (N9 #348 GUI parity)
    static let runArtifactGet = "run_artifact.get"
    static let runArtifactList = "run_artifact.list"
    static let runArtifactVersions = "run_artifact.versions"

    // MARK: - task
    static let taskAddArtifacts = "task.add_artifacts"
    static let taskCancel = "task.cancel"
    static let taskDelete = "task.delete"
    static let taskGet = "task.get"
    static let taskHealth = "task.health"
    static let taskList = "task.list"
    static let taskRerun = "task.rerun"
    static let taskStatus = "task.status"
    static let taskSubmit = "task.submit"
    static let taskSetReviewState = "task.set_review_state"
    static let evidenceList = "evidence.list"
    static let evidenceFailure = "evidence.failure"

    // MARK: - agent_studio
    static let agentStudioAgentChat = "agent_studio.agent.chat"
    static let agentStudioAgentRestoreVersion = "agent_studio.agent.restore_version"
    static let agentStudioAgentSnapshot = "agent_studio.agent.snapshot"
    static let agentStudioAgentVersions = "agent_studio.agent.versions"
    static let agentStudioAuditTrail = "agent_studio.audit.trail"
    static let agentStudioSessionLogs = "agent_studio.session.logs"

    // MARK: - marketplace
    static let marketplaceGet = "marketplace.get"
    static let marketplaceInstall = "marketplace.install"
    static let marketplaceListCategories = "marketplace.list_categories"
    static let marketplacePublish = "marketplace.publish"
    static let marketplaceSearch = "marketplace.search"
    static let marketplaceUninstall = "marketplace.uninstall"
    static let marketplaceUnpublish = "marketplace.unpublish"

    // MARK: - graph
    static let graphCreate = "graph.create"
    static let graphDelete = "graph.delete"
    static let graphExecute = "graph.execute"
    static let graphGet = "graph.get"
    static let graphList = "graph.list"
    static let graphUpdate = "graph.update"

    // MARK: - mlx
    static let mlxHealth = "mlx.health"
    static let mlxRestart = "mlx.restart"
    static let mlxSetModel = "mlx.set_model"
    static let mlxStart = "mlx.start"
    static let mlxStatus = "mlx.status"
    static let mlxStop = "mlx.stop"

    // MARK: - apikey
    static let apikeyCreate = "apikey.create"
    static let apikeyList = "apikey.list"
    static let apikeyRevoke = "apikey.revoke"
    static let apikeyRotate = "apikey.rotate"
    static let apikeyUpdate = "apikey.update"

    // MARK: - knowledge
    static let knowledgeCount = "knowledge.count"
    static let knowledgeDelete = "knowledge.delete"
    static let knowledgeIngest = "knowledge.ingest"
    static let knowledgeList = "knowledge.list"
    static let knowledgeSearch = "knowledge.search"

    // MARK: - style
    static let styleApply = "style.apply"
    static let styleCreate = "style.create"
    static let styleDelete = "style.delete"
    static let styleGet = "style.get"
    static let styleList = "style.list"

    // MARK: - cron
    static let cronList = "cron.list"
    static let cronListExecutions = "cron.list_executions"
    static let cronRegister = "cron.register"
    static let cronUnregister = "cron.unregister"

    // MARK: - tool
    static let toolDynamicRegister = "tool.dynamic_register"
    static let toolDynamicUnregister = "tool.dynamic_unregister"
    static let toolGet = "tool.get"
    static let toolList = "tool.list"

    // MARK: - deploy
    static let deployExport = "deploy.export"
    static let deployImport = "deploy.import"
    static let deployListFormats = "deploy.list_formats"

    // MARK: - env
    static let envHealthCheck = "env.health_check"
    static let envRepair = "env.repair"
    static let envRepairAll = "env.repair_all"

    // MARK: - hooks
    static let hooksList = "hooks.list"
    static let hooksRegister = "hooks.register"
    static let hooksTest = "hooks.test"

    // MARK: - kb
    static let kbBuild = "kb.build"
    static let kbQuery = "kb.query"
    static let kbStatus = "kb.status"

    // MARK: - rag
    static let ragQuery = "rag.query"
    static let ragRetrieve = "rag.retrieve"
    static let ragVectorSearch = "rag.vector_search"

    // MARK: - template
    static let templateGet = "template.get"
    static let templateInstantiate = "template.instantiate"
    static let templateList = "template.list"

    // MARK: - alert
    static let alertAcknowledge = "alert.acknowledge"
    static let alertList = "alert.list"

    // MARK: - budget
    static let budgetSet = "budget.set"
    static let budgetStatus = "budget.status"

    // MARK: - context
    static let contextCompact = "context.compact"
    static let contextUsage = "context.usage"

    // MARK: - permission
    static let permissionList = "permission.list"
    static let permissionUpdate = "permission.update"

    // MARK: - project
    static let projectList = "project.list"
    static let projectTasks = "project.tasks"

    // MARK: - system
    static let systemOfflineStatus = "system.offline_status"
    static let systemSetOffline = "system.set_offline"

    // MARK: - analytics
    static let analyticsAgentUsage = "analytics.agent_usage"

    // MARK: - audit
    static let auditList = "audit.list"

    // MARK: - dashboard
    static let dashboardOverview = "dashboard.overview"

    // MARK: - daemon
    // M2-1: daemon.status returns ws_port (M1-6). ws_enabled/ws_token pending upstream issue #315.
    static let daemonStatus = "daemon.status"

    // MARK: - hardware
    static let hardwareMetrics = "hardware.metrics"

    // MARK: - model
    static let modelStatus = "model.status"

    // MARK: - ping
    static let ping = "ping"

    // MARK: - research
    static let researchAdaptive = "research.adaptive"

    // MARK: - rpc
    static let rpcDiscover = "rpc.discover"

    // MARK: - auth (local-mode bootstrap: exchange daemon apikey for a local JWT)
    static let authLogin = "auth.login"

    // MARK: - session
    static let sessionList = "session.list"

    // MARK: - skill
    static let skillExecute = "skill.execute"

    // MARK: - verify
    static let verifyVerify = "verify.verify"

    // MARK: - guard (#344: fusion-guard UDS JSON-RPC, /tmp/fusion-guard.sock)
    static let guardPing = "guard.ping"
    static let guardEvaluate = "guard.evaluate"
    static let guardConfirm = "guard.confirm"
    static let guardTccReport = "guard.tcc.report"
    static let guardTccStatus = "guard.tcc.status"
    // #373: 规则 CRUD + 租户审计读迁移至 guard UDS (guard 为规则匹配+租户审计 SSOT)。上游 fg-ipc lib.rs:636-720。
    static let guardRuleList = "guard.rule.list"
    static let guardRuleAdd = "guard.rule.add"
    static let guardRuleUpdate = "guard.rule.update"
    static let guardRuleRemove = "guard.rule.remove"

    // MARK: - event (#346: fusion-event UDS JSON-RPC, /tmp/fusion-event.sock)
    static let eventHealth = "event.health"
    static let eventSubscribe = "event.subscribe"
    // FUNC-5 (审计product-0906 P3): eventPong 保留 — EventBridge 心跳回复用 (替换裸串, 见 EventBridge.swift)。
    static let eventPong = "event.pong"

    // MARK: - rule (#346: fusion-event rule mgmt via event daemon UDS)
    static let ruleAdd = "rule.add"
    static let ruleRemove = "rule.remove"
    static let ruleList = "rule.list"

    // L0-1 (P0-3): 幂等性分类. call() transient retry 仅对幂等方法 (timeout/disconnected 时重发安全).
    // 非幂等 (task.submit/agent.execute/cron.register/env.repair_all/agent.create/*.delete) 超时直接抛错,
    // 交上层处理 — 重发可致双执行/双创建. 默认非幂等 (新 mutation 方法不自动获重试, 安全失败).
    // 读动词 (list/get/status/health/count/ping/discover) 天然幂等. 显式幂等写白名单 (服务端声明幂等).
    private static let idempotentSuffixes: Set<String> = [
        ".list", ".get", ".status", ".health", ".count",
        ".list_categories", ".list_executions", ".list_skills", ".list_formats",
        ".list_recent", ".list_plans", ".list_pending_actions",
    ]
    private static let idempotentExplicit: Set<String> = [
        ping, rpcDiscover,
        mlxStatus, mlxHealth, envHealthCheck, taskHealth,
        hardwareMetrics, modelStatus, daemonStatus, systemOfflineStatus,
        dashboardOverview, analyticsAgentUsage, auditList, sessionList,
        memoryRecall, memoryRecallRelevant,
    ]
    static func isIdempotent(_ method: String) -> Bool {
        if idempotentExplicit.contains(method) { return true }
        for suf in idempotentSuffixes where method.hasSuffix(suf) { return true }
        return false
    }
}
