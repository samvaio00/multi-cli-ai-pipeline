import SwiftUI

struct SetupView: View {
    @Binding var projectRoot: String?

    var body: some View {
        VStack(spacing: 20) {
            Image(systemName: "folder.badge.questionmark")
                .font(.system(size: 48))
                .foregroundStyle(.secondary)

            Text("Project Directory Not Found")
                .font(.title2)
                .fontWeight(.bold)

            Text("Select the AI Pipeline project folder containing **app/main.py** to get started.")
                .font(.callout)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .frame(maxWidth: 400)

            Button {
                let panel = NSOpenPanel()
                panel.title = "Select AI Pipeline Project"
                panel.message = "Choose the folder containing app/main.py"
                panel.canChooseDirectories = true
                panel.canChooseFiles = false
                panel.allowsMultipleSelection = false
                if panel.runModal() == .OK, let url = panel.url {
                    if AppConfig.isProjectRoot(url.path) {
                        AppConfig.saveBreadcrumb(url.path)
                        projectRoot = url.path
                    } else {
                        projectRoot = nil // will keep showing this view
                    }
                }
            } label: {
                Label("Browse…", systemImage: "folder")
                    .padding(.horizontal, 8)
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.large)

            if projectRoot != nil && !AppConfig.isProjectRoot(projectRoot!) {
                Text("That folder doesn't contain app/main.py. Please try again.")
                    .font(.caption)
                    .foregroundStyle(.red)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}
