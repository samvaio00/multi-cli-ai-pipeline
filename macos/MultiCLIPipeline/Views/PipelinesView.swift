import SwiftUI

struct PipelinesView: View {
    @EnvironmentObject var store: AppStore
    @State private var showNew = false
    @State private var name = ""
    @State private var projectPath = ""
    @State private var enabledSteps: Set<String> = Set(["claude_plan", "kimi_alt", "gemini_review", "codex_implement"])

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                HStack {
                    Text("Pipelines")
                        .font(.largeTitle)
                        .fontWeight(.bold)
                    Spacer()
                    Button {
                        showNew.toggle()
                    } label: {
                        Label("New Pipeline", systemImage: "plus")
                    }
                    .buttonStyle(.borderedProminent)
                }

                if showNew {
                    newPipelineCard
                }

                if store.pipelines.isEmpty && !showNew {
                    VStack(spacing: 8) {
                        Image(systemName: "arrow.triangle.branch")
                            .font(.largeTitle)
                            .foregroundStyle(.tertiary)
                        Text("No pipelines configured")
                            .foregroundStyle(.secondary)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 40)
                } else {
                    ForEach(store.pipelines) { pipeline in
                        pipelineCard(pipeline)
                    }
                }
            }
            .padding(24)
        }
    }

    private var newPipelineCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("New Pipeline")
                .font(.headline)

            TextField("Name", text: $name)
                .textFieldStyle(.roundedBorder)

            HStack {
                TextField("Project path", text: $projectPath)
                    .textFieldStyle(.roundedBorder)
                Button("Browse…") {
                    let panel = NSOpenPanel()
                    panel.canChooseDirectories = true
                    panel.canChooseFiles = false
                    if panel.runModal() == .OK, let url = panel.url {
                        projectPath = url.path
                    }
                }
            }

            Text("Steps")
                .font(.subheadline)
                .fontWeight(.medium)

            ForEach(aiModels) { model in
                Toggle(isOn: Binding(
                    get: { enabledSteps.contains(model.id) },
                    set: { on in
                        if on { enabledSteps.insert(model.id) }
                        else { enabledSteps.remove(model.id) }
                    }
                )) {
                    HStack(spacing: 8) {
                        Image(systemName: model.icon)
                            .foregroundStyle(model.color)
                            .frame(width: 20)
                        Text("\(model.name) — \(model.role)")
                    }
                }
                .toggleStyle(.switch)
            }

            HStack {
                Button("Create") {
                    Task {
                        let body = PipelineCreate(
                            name: name,
                            description: "",
                            project_path: projectPath,
                            enabled_steps: aiModels.map(\.id).filter { enabledSteps.contains($0) }
                        )
                        try await store.createPipeline(body)
                        name = ""
                        projectPath = ""
                        showNew = false
                    }
                }
                .buttonStyle(.borderedProminent)
                .disabled(name.isEmpty || projectPath.isEmpty || enabledSteps.isEmpty)

                Button("Cancel") { showNew = false }
                    .buttonStyle(.bordered)
            }
        }
        .padding()
        .background(.quaternary, in: RoundedRectangle(cornerRadius: 10))
    }

    private func pipelineCard(_ p: Pipeline) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text(p.name)
                    .font(.headline)
                Spacer()
                Button {
                    NSWorkspace.shared.selectFile(nil, inFileViewerRootedAtPath: p.project_path)
                } label: {
                    Label("Open in Finder", systemImage: "folder")
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
            }

            HStack(spacing: 4) {
                Image(systemName: "folder")
                    .foregroundStyle(.secondary)
                    .font(.caption)
                Text(p.project_path)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .truncationMode(.middle)
            }

            HStack(spacing: 8) {
                ForEach(p.enabled_steps, id: \.self) { stepName in
                    if let model = modelFor(stepName: stepName) {
                        HStack(spacing: 4) {
                            Image(systemName: model.icon)
                                .font(.caption2)
                                .foregroundStyle(model.color)
                            Text(model.name)
                                .font(.caption)
                        }
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(model.color.opacity(0.1), in: Capsule())
                    }
                }
            }
        }
        .padding()
        .background(.quaternary, in: RoundedRectangle(cornerRadius: 10))
    }
}
