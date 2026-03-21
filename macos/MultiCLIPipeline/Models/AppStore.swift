import Foundation
import Combine

@MainActor
final class AppStore: ObservableObject {
    @Published var pipelines: [Pipeline] = []
    @Published var jobs: [Job] = []
    @Published var tools: [String: ToolStatus] = [:]
    @Published var templates: [String: String] = [:]
    @Published var selectedJob: Job?
    @Published var selectedSteps: [StepRun] = []
    @Published var selectedMessages: [ChatMessage] = []
    @Published var backendOnline = false
    @Published var authCheckDone = false
    @Published var authCheckRunning = false
    @Published var error: String?

    private var timer: Timer?
    private let api = APIClient.shared

    /// Whether a model is ready to use (available + auth passed).
    func isModelReady(_ toolName: String) -> Bool {
        tools[toolName]?.ready ?? false
    }

    func startPolling() {
        refresh()
        timer = Timer.scheduledTimer(withTimeInterval: 3, repeats: true) { [weak self] _ in
            Task { @MainActor in self?.refresh() }
        }
    }

    func stopPolling() {
        timer?.invalidate()
        timer = nil
    }

    func refresh() {
        Task {
            do {
                async let p = api.listPipelines()
                async let j = api.listJobs()
                async let t = api.tools()
                async let tmpl = api.listTemplates()
                pipelines = try await p
                jobs = try await j
                tools = try await t
                templates = try await tmpl

                let wasOffline = !backendOnline
                backendOnline = true
                error = nil

                // Trigger auth check once when backend first comes online
                if wasOffline && !authCheckDone && !authCheckRunning {
                    runAuthCheck()
                }

                if let sel = selectedJob {
                    async let steps = api.getSteps(sel.id)
                    async let msgs = api.getMessages(sel.id)
                    selectedSteps = try await steps
                    selectedMessages = try await msgs
                    selectedJob = jobs.first { $0.id == sel.id }
                }
            } catch {
                backendOnline = false
                self.error = "Backend offline — starting up…"
            }
        }
    }

    func runAuthCheck() {
        guard !authCheckRunning else { return }
        authCheckRunning = true
        Task {
            if let result = try? await api.runAuthCheck() {
                tools = result
                authCheckDone = true
            }
            authCheckRunning = false
        }
    }

    func selectJob(_ job: Job) {
        selectedJob = job
        Task {
            async let steps = api.getSteps(job.id)
            async let msgs = api.getMessages(job.id)
            selectedSteps = (try? await steps) ?? []
            selectedMessages = (try? await msgs) ?? []
        }
    }

    func clearSelection() {
        selectedJob = nil
        selectedSteps = []
        selectedMessages = []
    }

    func createPipeline(_ body: PipelineCreate) async throws {
        _ = try await api.createPipeline(body)
        refresh()
    }

    func runJob(pipelineId: Int, task: String) async throws -> Job {
        let job = try await api.runJob(pipelineId: pipelineId, task: task)
        refresh()
        selectJob(job)
        return job
    }

    func sendFollowUp(_ jobId: Int, content: String) async {
        _ = try? await api.sendMessage(jobId, content: content)
        refresh()
    }

    func updateJob(_ id: Int, taskText: String) async {
        _ = try? await api.updateJob(id, taskText: taskText)
        refresh()
    }

    func redoJob(_ id: Int, taskText: String? = nil) async {
        if let job = try? await api.redoJob(id, taskText: taskText) {
            refresh()
            selectJob(job)
        }
    }

    func retryJob(_ id: Int) async {
        _ = try? await api.retryJob(id)
        refresh()
    }

    func cancelJob(_ id: Int) async {
        _ = try? await api.cancelJob(id)
        refresh()
    }

    func viewFile(_ path: String) async -> String {
        (try? await api.viewFile(path)) ?? "Unable to load file."
    }

    func saveTemplate(name: String, content: String) async {
        try? await api.saveTemplate(name: name, content: content)
        refresh()
    }
}
