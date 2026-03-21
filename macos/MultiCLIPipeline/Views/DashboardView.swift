import SwiftUI

struct DashboardView: View {
    @EnvironmentObject var store: AppStore

    private var recentJobs: [Job] { Array(store.jobs.prefix(5)) }
    private var runningCount: Int { store.jobs.filter { $0.status == "running" }.count }
    private var succeededCount: Int { store.jobs.filter { $0.status == "succeeded" }.count }
    private var failedCount: Int { store.jobs.filter { $0.status == "failed" }.count }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                // Header
                Text("Dashboard")
                    .font(.largeTitle)
                    .fontWeight(.bold)

                // Backend status
                if !store.backendOnline {
                    HStack(spacing: 8) {
                        ProgressView()
                            .controlSize(.small)
                        Text("Starting backend server…")
                            .foregroundStyle(.secondary)
                    }
                    .padding()
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(.blue.opacity(0.08), in: RoundedRectangle(cornerRadius: 10))
                }

                // Stats row
                HStack(spacing: 16) {
                    StatCard(title: "Total Jobs", value: "\(store.jobs.count)", icon: "number", color: .primary)
                    StatCard(title: "Running", value: "\(runningCount)", icon: "play.circle.fill", color: .blue)
                    StatCard(title: "Succeeded", value: "\(succeededCount)", icon: "checkmark.circle.fill", color: .green)
                    StatCard(title: "Failed", value: "\(failedCount)", icon: "xmark.circle.fill", color: .red)
                }

                // Tool health
                VStack(alignment: .leading, spacing: 12) {
                    HStack {
                        Text("AI Tools")
                            .font(.headline)
                        Spacer()
                        if store.authCheckRunning {
                            HStack(spacing: 4) {
                                ProgressView().controlSize(.mini)
                                Text("Checking subscriptions…")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                        } else if store.authCheckDone {
                            Button {
                                store.authCheckDone = false
                                store.runAuthCheck()
                            } label: {
                                Label("Re-check", systemImage: "arrow.clockwise")
                                    .font(.caption)
                            }
                            .buttonStyle(.bordered)
                            .controlSize(.mini)
                        }
                    }

                    HStack(spacing: 12) {
                        ForEach(aiModels) { model in
                            let status = store.tools[model.name.lowercased()]
                            let ready = status?.ready ?? false
                            let available = status?.available ?? false
                            let errorMsg = status?.error

                            VStack(alignment: .leading, spacing: 6) {
                                HStack(spacing: 8) {
                                    Image(systemName: model.icon)
                                        .foregroundStyle(ready ? model.color : .gray)
                                        .frame(width: 20)
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(model.name)
                                            .font(.subheadline)
                                            .fontWeight(.medium)
                                        Text(model.role)
                                            .font(.caption)
                                            .foregroundStyle(.secondary)
                                    }
                                    Spacer()
                                    if store.authCheckRunning && !store.authCheckDone {
                                        ProgressView().controlSize(.mini)
                                    } else if ready {
                                        Image(systemName: "checkmark.circle.fill")
                                            .foregroundStyle(.green)
                                            .font(.caption)
                                    } else if available {
                                        Image(systemName: "exclamationmark.triangle.fill")
                                            .foregroundStyle(.yellow)
                                            .font(.caption)
                                    } else {
                                        Image(systemName: "xmark.circle.fill")
                                            .foregroundStyle(.red.opacity(0.6))
                                            .font(.caption)
                                    }
                                }
                                if let err = errorMsg, !ready {
                                    Text(err)
                                        .font(.caption2)
                                        .foregroundStyle(.red)
                                        .lineLimit(2)
                                }
                                if !available {
                                    Text("Not installed")
                                        .font(.caption2)
                                        .foregroundStyle(.secondary)
                                } else if ready {
                                    Text("Ready")
                                        .font(.caption2)
                                        .foregroundStyle(.green)
                                } else if store.authCheckDone {
                                    Text("Disabled for session")
                                        .font(.caption2)
                                        .foregroundStyle(.orange)
                                }
                            }
                            .padding(10)
                            .frame(maxWidth: .infinity)
                            .background(Color.secondary.opacity(ready ? 0.12 : 0.05), in: RoundedRectangle(cornerRadius: 8))
                            .opacity(ready ? 1.0 : 0.7)
                        }
                    }
                }

                // Recent jobs
                VStack(alignment: .leading, spacing: 12) {
                    Text("Recent Jobs")
                        .font(.headline)

                    if recentJobs.isEmpty {
                        Text("No jobs yet. Go to New Job to get started.")
                            .foregroundStyle(.secondary)
                            .padding()
                    } else {
                        ForEach(recentJobs) { job in
                            JobRow(job: job)
                                .onTapGesture { store.selectJob(job) }
                        }
                    }
                }

                // Model pipeline explanation
                VStack(alignment: .leading, spacing: 12) {
                    Text("How the Pipeline Works")
                        .font(.headline)

                    HStack(spacing: 0) {
                        ForEach(Array(aiModels.enumerated()), id: \.element.id) { idx, model in
                            VStack(spacing: 6) {
                                Image(systemName: model.icon)
                                    .font(.title2)
                                    .foregroundStyle(model.color)
                                Text(model.name)
                                    .font(.caption)
                                    .fontWeight(.semibold)
                                Text(model.strength)
                                    .font(.caption2)
                                    .foregroundStyle(.secondary)
                                    .multilineTextAlignment(.center)
                            }
                            .frame(maxWidth: .infinity)
                            if idx < aiModels.count - 1 {
                                Image(systemName: "chevron.right")
                                    .foregroundStyle(.tertiary)
                            }
                        }
                    }
                    .padding()
                    .background(.quaternary, in: RoundedRectangle(cornerRadius: 10))
                }
            }
            .padding(24)
        }
    }
}

struct StatCard: View {
    let title: String
    let value: String
    let icon: String
    let color: Color

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Image(systemName: icon)
                    .foregroundStyle(color)
                Spacer()
            }
            Text(value)
                .font(.title)
                .fontWeight(.bold)
            Text(title)
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(.quaternary, in: RoundedRectangle(cornerRadius: 10))
    }
}

struct JobRow: View {
    let job: Job

    var statusColor: Color {
        switch job.status {
        case "running": return .blue
        case "succeeded": return .green
        case "failed": return .red
        case "cancelled": return .gray
        default: return .secondary
        }
    }

    var statusIcon: String {
        switch job.status {
        case "running": return "play.circle.fill"
        case "succeeded": return "checkmark.circle.fill"
        case "failed": return "xmark.circle.fill"
        case "cancelled": return "minus.circle.fill"
        case "queued": return "clock.fill"
        default: return "circle"
        }
    }

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: statusIcon)
                .foregroundStyle(statusColor)
                .frame(width: 20)

            VStack(alignment: .leading, spacing: 2) {
                Text("Job #\(job.id)")
                    .fontWeight(.medium)
                Text(job.task_text)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }

            Spacer()

            if let model = modelFor(stepName: job.current_step) {
                HStack(spacing: 4) {
                    Image(systemName: model.icon)
                        .font(.caption)
                        .foregroundStyle(model.color)
                    Text(model.name)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }

            Text(job.status.capitalized)
                .font(.caption)
                .fontWeight(.medium)
                .foregroundStyle(statusColor)
                .padding(.horizontal, 8)
                .padding(.vertical, 3)
                .background(statusColor.opacity(0.1), in: Capsule())
        }
        .padding(10)
        .background(.quaternary.opacity(0.5), in: RoundedRectangle(cornerRadius: 8))
        .contentShape(Rectangle())
        .contextMenu {
            if !job.run_dir.isEmpty && job.run_dir != "pending" {
                Button {
                    NSWorkspace.shared.selectFile(nil, inFileViewerRootedAtPath: job.run_dir)
                } label: {
                    Label("Open Run Artifacts in Finder", systemImage: "doc.on.doc")
                }
            }
        }
    }
}
