import Foundation

actor APIClient {
    static let shared = APIClient()
    private var base: String { AppConfig.backendBaseURL }
    private let decoder = JSONDecoder()
    private let encoder = JSONEncoder()

    // MARK: - Health

    func tools() async throws -> [String: ToolStatus] {
        try await get("/health/tools")
    }

    func runAuthCheck() async throws -> [String: ToolStatus] {
        try await post("/health/check", body: Optional<String>.none)
    }

    // MARK: - Pipelines

    func listPipelines() async throws -> [Pipeline] {
        try await get("/pipelines")
    }

    func createPipeline(_ body: PipelineCreate) async throws -> Pipeline {
        try await post("/pipelines", body: body)
    }

    // MARK: - Jobs

    func listJobs() async throws -> [Job] {
        try await get("/jobs")
    }

    func getJob(_ id: Int) async throws -> Job {
        try await get("/jobs/\(id)")
    }

    func getSteps(_ jobId: Int) async throws -> [StepRun] {
        try await get("/jobs/\(jobId)/steps")
    }

    func runJob(pipelineId: Int, task: String) async throws -> Job {
        try await post("/jobs/run", body: JobCreate(pipeline_id: pipelineId, task_text: task))
    }

    func updateJob(_ id: Int, taskText: String) async throws -> Job {
        try await put("/jobs/\(id)", body: JobUpdate(task_text: taskText))
    }

    func redoJob(_ id: Int, taskText: String? = nil) async throws -> Job {
        if let text = taskText {
            return try await post("/jobs/\(id)/redo", body: JobUpdate(task_text: text))
        }
        return try await post("/jobs/\(id)/redo", body: Optional<String>.none)
    }

    func retryJob(_ id: Int) async throws -> Job {
        try await post("/jobs/\(id)/retry", body: Optional<String>.none)
    }

    func cancelJob(_ id: Int) async throws -> Job {
        try await post("/jobs/\(id)/cancel", body: Optional<String>.none)
    }

    // MARK: - Chat

    func getMessages(_ jobId: Int) async throws -> [ChatMessage] {
        try await get("/jobs/\(jobId)/messages")
    }

    func sendMessage(_ jobId: Int, content: String) async throws -> ChatMessage {
        try await post("/jobs/\(jobId)/messages", body: ChatMessageCreate(content: content))
    }

    // MARK: - Files

    func viewFile(_ path: String) async throws -> String {
        guard let encoded = path.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed),
              let url = URL(string: "\(base)/files/view?path=\(encoded)") else {
            throw URLError(.badURL)
        }
        let (data, _) = try await URLSession.shared.data(from: url)
        return String(data: data, encoding: .utf8) ?? ""
    }

    func listTemplates() async throws -> [String: String] {
        try await get("/files/templates")
    }

    func saveTemplate(name: String, content: String) async throws {
        let _: [String: Bool] = try await post("/files/templates", body: TemplateUpdate(name: name, content: content))
    }

    // MARK: - Internals

    private func get<T: Decodable>(_ path: String) async throws -> T {
        guard let url = URL(string: "\(base)\(path)") else { throw URLError(.badURL) }
        let (data, _) = try await URLSession.shared.data(from: url)
        return try decoder.decode(T.self, from: data)
    }

    private func put<T: Decodable, B: Encodable>(_ path: String, body: B) async throws -> T {
        guard let url = URL(string: "\(base)\(path)") else { throw URLError(.badURL) }
        var request = URLRequest(url: url)
        request.httpMethod = "PUT"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.httpBody = try encoder.encode(body)
        let (data, _) = try await URLSession.shared.data(for: request)
        return try decoder.decode(T.self, from: data)
    }

    private func post<T: Decodable, B: Encodable>(_ path: String, body: B) async throws -> T {
        guard let url = URL(string: "\(base)\(path)") else { throw URLError(.badURL) }
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        if !(body is Optional<String>) {
            request.httpBody = try encoder.encode(body)
        }
        let (data, _) = try await URLSession.shared.data(for: request)
        return try decoder.decode(T.self, from: data)
    }
}
