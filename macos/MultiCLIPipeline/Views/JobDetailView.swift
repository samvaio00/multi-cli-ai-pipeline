import SwiftUI

struct JobDetailView: View {
    @EnvironmentObject var store: AppStore
    let job: Job
    let steps: [StepRun]
    let messages: [ChatMessage]

    @State private var inputText = ""
    @State private var fileContent: String?
    @State private var fileTitle: String?

    private var isJobBusy: Bool {
        job.status == "running" || job.status == "queued"
    }

    var body: some View {
        VStack(spacing: 0) {
            // Top bar
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Job #\(job.id)")
                        .font(.headline)
                    if let pipeline = store.pipelines.first(where: { $0.id == job.pipeline_id }) {
                        Text(pipeline.name)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
                Spacer()

                Menu {
                    if let pipeline = store.pipelines.first(where: { $0.id == job.pipeline_id }) {
                        Button {
                            NSWorkspace.shared.selectFile(nil, inFileViewerRootedAtPath: pipeline.project_path)
                        } label: {
                            Label("Open Project in Finder", systemImage: "folder")
                        }
                    }
                    if !job.run_dir.isEmpty && job.run_dir != "pending" {
                        Button {
                            NSWorkspace.shared.selectFile(nil, inFileViewerRootedAtPath: job.run_dir)
                        } label: {
                            Label("Open Run Artifacts in Finder", systemImage: "doc.on.doc")
                        }
                    }
                } label: {
                    Label("Open", systemImage: "folder")
                }
                .menuStyle(.borderlessButton)
                .frame(width: 70)

                statusBadge
                if isJobBusy {
                    Button {
                        Task { await store.cancelJob(job.id) }
                    } label: {
                        Label("Cancel", systemImage: "stop.fill")
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.small)
                    .tint(.red)
                }
                if job.status == "failed" || job.status == "cancelled" {
                    Button {
                        Task { await store.retryJob(job.id) }
                    } label: {
                        Label("Retry", systemImage: "arrow.clockwise")
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.small)
                    .tint(.orange)
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 10)
            .background(.bar)

            Divider()

            // Chat area
            ScrollViewReader { proxy in
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 12) {
                        ForEach(messages) { msg in
                            ChatBubble(message: msg)
                                .id(msg.id)
                        }

                        // Inline step progress for current round
                        if isJobBusy {
                            runningStepsView
                        }

                        // File viewer inline
                        if let content = fileContent, let title = fileTitle {
                            fileViewerCard(title: title, content: content)
                        }
                    }
                    .padding(16)
                }
                .onChange(of: messages.count) { _, _ in
                    if let last = messages.last {
                        withAnimation {
                            proxy.scrollTo(last.id, anchor: .bottom)
                        }
                    }
                }
            }

            // Step files row (collapsible)
            if !steps.isEmpty {
                Divider()
                stepsBar
            }

            Divider()

            // Input bar
            HStack(spacing: 10) {
                TextField("Send a follow-up…", text: $inputText)
                    .textFieldStyle(.plain)
                    .onSubmit { sendMessage() }

                Button {
                    sendMessage()
                } label: {
                    Image(systemName: "arrow.up.circle.fill")
                        .font(.title2)
                }
                .buttonStyle(.plain)
                .foregroundStyle(canSend ? Color.accentColor : Color.gray)
                .disabled(!canSend)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 10)
            .background(.bar)
        }
    }

    private var canSend: Bool {
        !inputText.trimmingCharacters(in: .whitespaces).isEmpty && !isJobBusy
    }

    private func sendMessage() {
        guard canSend else { return }
        let text = inputText
        inputText = ""
        Task { await store.sendFollowUp(job.id, content: text) }
    }

    // MARK: - Running steps indicator

    private var runningStepsView: some View {
        HStack(spacing: 8) {
            ProgressView()
                .controlSize(.small)
            if let model = modelFor(stepName: job.current_step) {
                Image(systemName: model.icon)
                    .foregroundStyle(model.color)
                Text("\(model.name) is working…")
                    .font(.callout)
                    .foregroundStyle(.secondary)
            } else {
                Text("Processing…")
                    .font(.callout)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(.blue.opacity(0.06), in: RoundedRectangle(cornerRadius: 10))
    }

    // MARK: - Steps file bar

    @State private var expandedStepId: Int?

    private var stepsBar: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 6) {
                ForEach(steps.sorted(by: { $0.order_index < $1.order_index })) { step in
                    let model = modelFor(stepName: step.step_name)
                    let color = stepColor(step)

                    Menu {
                        Button("View Input") {
                            loadFile(step.input_file, title: "\(model?.name ?? step.step_name) — Input")
                        }
                        Button("View Output") {
                            loadFile(step.output_file, title: "\(model?.name ?? step.step_name) — Output")
                        }
                        Button("View Stdout") {
                            loadFile(step.stdout_file, title: "\(model?.name ?? step.step_name) — Stdout")
                        }
                        Button("View Stderr") {
                            loadFile(step.stderr_file, title: "\(model?.name ?? step.step_name) — Stderr")
                        }
                    } label: {
                        HStack(spacing: 4) {
                            Circle()
                                .fill(color)
                                .frame(width: 6, height: 6)
                            if let model {
                                Image(systemName: model.icon)
                                    .font(.caption2)
                                    .foregroundStyle(model.color)
                            }
                            Text(model?.name ?? step.step_name)
                                .font(.caption2)
                        }
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(.quaternary, in: Capsule())
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 6)
        }
    }

    private func stepColor(_ step: StepRun) -> Color {
        switch step.status {
        case "running": return .blue
        case "succeeded": return .green
        case "failed": return .red
        default: return .gray
        }
    }

    private func loadFile(_ path: String, title: String) {
        fileTitle = title
        Task { fileContent = await store.viewFile(path) }
    }

    private func fileViewerCard(title: String, content: String) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text(title)
                    .font(.caption)
                    .fontWeight(.semibold)
                Spacer()
                Button {
                    fileContent = nil
                    fileTitle = nil
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundStyle(.secondary)
                }
                .buttonStyle(.plain)
            }
            ScrollView {
                Text(content)
                    .font(.system(.caption2, design: .monospaced))
                    .textSelection(.enabled)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .frame(maxHeight: 300)
        }
        .padding(10)
        .background(.background, in: RoundedRectangle(cornerRadius: 8))
        .overlay(
            RoundedRectangle(cornerRadius: 8)
                .stroke(.quaternary, lineWidth: 1)
        )
    }

    private var statusBadge: some View {
        let color: Color = {
            switch job.status {
            case "running": return .blue
            case "succeeded": return .green
            case "failed": return .red
            case "cancelled": return .gray
            default: return .secondary
            }
        }()
        return HStack(spacing: 4) {
            if isJobBusy {
                ProgressView().controlSize(.mini)
            }
            Text(job.status.capitalized)
                .font(.caption)
                .fontWeight(.medium)
        }
        .foregroundStyle(color)
        .padding(.horizontal, 8)
        .padding(.vertical, 3)
        .background(color.opacity(0.1), in: Capsule())
    }
}

// MARK: - Chat Bubble

struct ChatBubble: View {
    let message: ChatMessage

    var body: some View {
        HStack(alignment: .top, spacing: 0) {
            if message.role == "user" {
                Spacer(minLength: 60)
            }

            VStack(alignment: message.role == "user" ? .trailing : .leading, spacing: 4) {
                Text(message.content)
                    .font(.callout)
                    .textSelection(.enabled)
                    .padding(10)
                    .background(
                        message.role == "user"
                            ? Color.accentColor.opacity(0.12)
                            : Color.secondary.opacity(0.08),
                        in: RoundedRectangle(cornerRadius: 12)
                    )
            }

            if message.role == "assistant" {
                Spacer(minLength: 60)
            }
        }
    }
}
