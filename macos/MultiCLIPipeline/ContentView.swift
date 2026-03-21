import SwiftUI

enum SidebarItem: String, CaseIterable, Identifiable {
    case dashboard = "Dashboard"
    case newJob = "New Job"
    case jobs = "Jobs"
    case pipelines = "Pipelines"
    case templates = "Templates"

    var id: String { rawValue }

    var icon: String {
        switch self {
        case .dashboard: return "square.grid.2x2"
        case .newJob: return "plus.circle"
        case .jobs: return "bubble.left.and.bubble.right"
        case .pipelines: return "arrow.triangle.branch"
        case .templates: return "doc.text"
        }
    }
}

struct ContentView: View {
    @EnvironmentObject var store: AppStore
    @State private var selection: SidebarItem = .dashboard

    var body: some View {
        NavigationSplitView {
            List(SidebarItem.allCases, selection: $selection) { item in
                Label(item.rawValue, systemImage: item.icon)
                    .tag(item)
            }
            .listStyle(.sidebar)
            .navigationSplitViewColumnWidth(min: 180, ideal: 200)
        } detail: {
            Group {
                switch selection {
                case .dashboard:
                    DashboardView()
                case .newJob:
                    NewJobView(onLaunched: { selection = .jobs })
                case .jobs:
                    JobsView()
                case .pipelines:
                    PipelinesView()
                case .templates:
                    TemplatesView()
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .navigationSplitViewStyle(.balanced)
        .onAppear { store.startPolling() }
        .onDisappear { store.stopPolling() }
    }
}
