import SwiftUI

struct JobsView: View {
    @EnvironmentObject var store: AppStore

    var body: some View {
        HSplitView {
            // Left: job list
            VStack(alignment: .leading, spacing: 0) {
                Text("Jobs")
                    .font(.largeTitle)
                    .fontWeight(.bold)
                    .padding(.horizontal, 20)
                    .padding(.top, 20)
                    .padding(.bottom, 12)

                if store.jobs.isEmpty {
                    VStack(spacing: 8) {
                        Image(systemName: "tray")
                            .font(.largeTitle)
                            .foregroundStyle(.tertiary)
                        Text("No jobs yet")
                            .foregroundStyle(.secondary)
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                } else {
                    List(store.jobs, selection: Binding(
                        get: { store.selectedJob?.id },
                        set: { id in
                            if let id, let job = store.jobs.first(where: { $0.id == id }) {
                                store.selectJob(job)
                            }
                        }
                    )) { job in
                        JobRow(job: job)
                            .tag(job.id)
                            .listRowSeparator(.hidden)
                    }
                    .listStyle(.plain)
                }
            }
            .frame(minWidth: 300)

            // Right: chat detail
            if let job = store.selectedJob {
                JobDetailView(
                    job: job,
                    steps: store.selectedSteps,
                    messages: store.selectedMessages
                )
            } else {
                VStack(spacing: 8) {
                    Image(systemName: "bubble.left.and.bubble.right")
                        .font(.largeTitle)
                        .foregroundStyle(.tertiary)
                    Text("Select a job to view conversation")
                        .foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
    }
}
