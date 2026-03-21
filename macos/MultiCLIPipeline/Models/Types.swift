import Foundation

struct Pipeline: Codable, Identifiable {
    let id: Int
    var name: String
    var description: String
    var project_path: String
    var enabled_steps: [String]
    let created_at: String
    let updated_at: String
}

struct PipelineCreate: Codable {
    var name: String
    var description: String
    var project_path: String
    var enabled_steps: [String]
}

struct Job: Codable, Identifiable {
    let id: Int
    let pipeline_id: Int
    let task_text: String
    let status: String
    let current_step: String
    let created_at: String
    let started_at: String?
    let finished_at: String?
    let error_message: String
    let run_dir: String
}

struct StepRun: Codable, Identifiable {
    let id: Int
    let job_id: Int
    let step_name: String
    let order_index: Int
    let status: String
    let started_at: String?
    let finished_at: String?
    let command: String
    let input_file: String
    let output_file: String
    let stdout_file: String
    let stderr_file: String
    let exit_code: Int?
    let error_message: String
}

struct JobCreate: Codable {
    let pipeline_id: Int
    let task_text: String
}

struct JobUpdate: Codable {
    let task_text: String
}

struct ChatMessage: Codable, Identifiable {
    let id: Int
    let job_id: Int
    let role: String      // "user" or "assistant"
    let content: String
    let created_at: String
    let step_round: Int?
}

struct ChatMessageCreate: Codable {
    let content: String
}

struct ToolStatus: Codable {
    let available: Bool
    let ready: Bool
    let error: String?
    let version: String?
}

struct TemplateUpdate: Codable {
    let name: String
    let content: String
}
