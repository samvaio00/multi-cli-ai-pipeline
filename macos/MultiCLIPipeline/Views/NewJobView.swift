import SwiftUI

struct NewJobView: View {
    @EnvironmentObject var store: AppStore
    var onLaunched: () -> Void = {}

    @State private var selectedPipelineId: Int?
    @State private var task = ""
    @State private var projectPath = ""
    @State private var pipelineName = ""
    @State private var showNewPipeline = false
    @State private var autoSteps: [String] = []
    @State private var isRunning = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                Text("New Job")
                    .font(.largeTitle)
                    .fontWeight(.bold)

                // Step 1: Select or create pipeline
                VStack(alignment: .leading, spacing: 12) {
                    Label("Project", systemImage: "folder")
                        .font(.headline)

                    if store.pipelines.isEmpty && !showNewPipeline {
                        Button("Create your first pipeline") { showNewPipeline = true }
                            .buttonStyle(.borderedProminent)
                    } else if !showNewPipeline {
                        Picker("Pipeline", selection: $selectedPipelineId) {
                            Text("Select a pipeline…").tag(nil as Int?)
                            ForEach(store.pipelines) { p in
                                Text("\(p.name) — \(p.project_path)").tag(p.id as Int?)
                            }
                        }
                        .labelsHidden()

                        Button("or create new…") { showNewPipeline = true }
                            .buttonStyle(.link)
                            .font(.caption)
                    }

                    if showNewPipeline {
                        newPipelineForm
                    }
                }
                .padding()
                .background(.quaternary, in: RoundedRectangle(cornerRadius: 10))

                // Step 2: Task
                VStack(alignment: .leading, spacing: 12) {
                    Label("What do you want to do?", systemImage: "text.alignleft")
                        .font(.headline)

                    TextEditor(text: $task)
                        .font(.body)
                        .frame(minHeight: 100)
                        .scrollContentBackground(.hidden)
                        .padding(8)
                        .background(.background, in: RoundedRectangle(cornerRadius: 8))
                        .overlay(
                            RoundedRectangle(cornerRadius: 8)
                                .stroke(.quaternary, lineWidth: 1)
                        )
                        .onChange(of: task) { _, newValue in
                            autoSteps = recommendedSteps(for: newValue).filter { step in
                                guard let model = modelFor(stepName: step) else { return true }
                                return store.isModelReady(model.name.lowercased())
                            }
                        }
                        .onAppear {
                            // Initialize with all ready models
                            autoSteps = aiModels.filter { store.isModelReady($0.name.lowercased()) }.map(\.id)
                        }

                    if task.isEmpty {
                        Text("Describe the task — the AI pipeline will handle it step by step.")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
                .padding()
                .background(.quaternary, in: RoundedRectangle(cornerRadius: 10))

                // Step 3: Auto-assigned models
                VStack(alignment: .leading, spacing: 12) {
                    Label("AI Models", systemImage: "cpu")
                        .font(.headline)
                    Text("Auto-selected based on your task. You can toggle them.")
                        .font(.caption)
                        .foregroundStyle(.secondary)

                    ForEach(aiModels) { model in
                        let isReady = store.isModelReady(model.name.lowercased())
                        let isEnabled = autoSteps.contains(model.id)
                        let matches = matchedAttributes(for: task)
                        let attrs = matches.first(where: { $0.model.id == model.id })?.matched ?? []
                        HStack(spacing: 12) {
                            Image(systemName: model.icon)
                                .font(.title3)
                                .foregroundStyle(isEnabled ? model.color : .gray)
                                .frame(width: 28)

                            VStack(alignment: .leading, spacing: 4) {
                                HStack {
                                    Text(model.name)
                                        .fontWeight(.medium)
                                    Text("·")
                                        .foregroundStyle(.tertiary)
                                    Text(model.role)
                                        .font(.callout)
                                        .foregroundStyle(.secondary)
                                }

                                if !attrs.isEmpty {
                                    HStack(spacing: 4) {
                                        ForEach(attrs) { attr in
                                            HStack(spacing: 3) {
                                                Image(systemName: attr.icon)
                                                    .font(.caption2)
                                                Text(attr.label)
                                                    .font(.caption2)
                                            }
                                            .padding(.horizontal, 6)
                                            .padding(.vertical, 2)
                                            .background(model.color.opacity(0.12), in: Capsule())
                                            .foregroundStyle(model.color)
                                        }
                                    }
                                } else {
                                    HStack(spacing: 4) {
                                        ForEach(model.attributes) { attr in
                                            Text(attr.label)
                                                .font(.caption2)
                                                .padding(.horizontal, 5)
                                                .padding(.vertical, 1)
                                                .background(.quaternary, in: Capsule())
                                                .foregroundStyle(.secondary)
                                        }
                                    }
                                }
                            }

                            Spacer()

                            if !isReady {
                                Text("Unavailable")
                                    .font(.caption2)
                                    .foregroundStyle(.orange)
                                    .padding(.horizontal, 6)
                                    .padding(.vertical, 2)
                                    .background(.orange.opacity(0.1), in: Capsule())
                            }

                            Toggle("", isOn: Binding(
                                get: { autoSteps.contains(model.id) },
                                set: { on in
                                    if on { autoSteps.append(model.id) }
                                    else { autoSteps.removeAll { $0 == model.id } }
                                }
                            ))
                            .labelsHidden()
                            .toggleStyle(.switch)
                            .disabled(!isReady)
                        }
                        .padding(10)
                        .background(isEnabled && isReady ? model.color.opacity(0.06) : .clear, in: RoundedRectangle(cornerRadius: 8))
                        .opacity(isReady ? 1.0 : 0.5)
                    }
                }
                .padding()
                .background(.quaternary, in: RoundedRectangle(cornerRadius: 10))

                // Launch
                HStack {
                    Spacer()
                    Button {
                        launchJob()
                    } label: {
                        Label(isRunning ? "Launching…" : "Start Conversation", systemImage: "play.fill")
                            .padding(.horizontal, 8)
                    }
                    .buttonStyle(.borderedProminent)
                    .controlSize(.large)
                    .disabled(!canRun || isRunning)
                }
            }
            .padding(24)
        }
    }

    private var canRun: Bool {
        (selectedPipelineId != nil || (showNewPipeline && !pipelineName.isEmpty && !projectPath.isEmpty))
        && !task.trimmingCharacters(in: .whitespaces).isEmpty
        && !autoSteps.isEmpty
    }

    private var newPipelineForm: some View {
        VStack(alignment: .leading, spacing: 10) {
            TextField("Pipeline name", text: $pipelineName)
                .textFieldStyle(.roundedBorder)

            HStack {
                TextField("Project path", text: $projectPath)
                    .textFieldStyle(.roundedBorder)
                Button("Browse…") {
                    let panel = NSOpenPanel()
                    panel.canChooseDirectories = true
                    panel.canChooseFiles = false
                    panel.allowsMultipleSelection = false
                    if panel.runModal() == .OK, let url = panel.url {
                        projectPath = url.path
                    }
                }
            }

            HStack {
                Button("Save Pipeline") {
                    Task {
                        let body = PipelineCreate(
                            name: pipelineName,
                            description: "",
                            project_path: projectPath,
                            enabled_steps: autoSteps
                        )
                        try await store.createPipeline(body)
                        selectedPipelineId = store.pipelines.last?.id
                        showNewPipeline = false
                    }
                }
                .buttonStyle(.borderedProminent)
                .disabled(pipelineName.isEmpty || projectPath.isEmpty)

                Button("Cancel") { showNewPipeline = false }
                    .buttonStyle(.bordered)
            }
        }
        .padding()
        .background(.background, in: RoundedRectangle(cornerRadius: 8))
    }

    private func launchJob() {
        isRunning = true
        Task {
            if showNewPipeline && selectedPipelineId == nil {
                let body = PipelineCreate(
                    name: pipelineName,
                    description: "",
                    project_path: projectPath,
                    enabled_steps: autoSteps
                )
                try await store.createPipeline(body)
                selectedPipelineId = store.pipelines.last?.id
                showNewPipeline = false
            }

            guard let pid = selectedPipelineId else { isRunning = false; return }
            _ = try await store.runJob(pipelineId: pid, task: task)
            isRunning = false
            task = ""
            // Navigate to the Jobs tab to see the chat
            onLaunched()
        }
    }
}
