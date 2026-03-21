import SwiftUI

struct TemplatesView: View {
    @EnvironmentObject var store: AppStore
    @State private var selectedTemplate: String?
    @State private var editContent = ""
    @State private var saved = false

    private var sortedNames: [String] {
        store.templates.keys.sorted()
    }

    var body: some View {
        HSplitView {
            // Template list
            VStack(alignment: .leading, spacing: 0) {
                Text("Templates")
                    .font(.largeTitle)
                    .fontWeight(.bold)
                    .padding(.horizontal, 20)
                    .padding(.top, 20)
                    .padding(.bottom, 12)

                List(sortedNames, id: \.self, selection: $selectedTemplate) { name in
                    let stepName = name.replacingOccurrences(of: ".md", with: "")
                    let model = modelFor(stepName: stepName)

                    HStack(spacing: 10) {
                        if let model {
                            Image(systemName: model.icon)
                                .foregroundStyle(model.color)
                                .frame(width: 20)
                        }
                        VStack(alignment: .leading, spacing: 2) {
                            Text(model?.name ?? name)
                                .fontWeight(.medium)
                            Text(model?.strength ?? name)
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }
                    .tag(name)
                }
                .listStyle(.plain)
                .onChange(of: selectedTemplate) { _, newValue in
                    if let name = newValue {
                        editContent = store.templates[name] ?? ""
                        saved = false
                    }
                }
            }
            .frame(minWidth: 220, maxWidth: 280)

            // Editor
            if let name = selectedTemplate {
                VStack(alignment: .leading, spacing: 12) {
                    HStack {
                        let stepName = name.replacingOccurrences(of: ".md", with: "")
                        if let model = modelFor(stepName: stepName) {
                            Image(systemName: model.icon)
                                .foregroundStyle(model.color)
                            Text("\(model.name) Prompt Template")
                                .font(.headline)
                        } else {
                            Text(name)
                                .font(.headline)
                        }

                        Spacer()

                        if saved {
                            Label("Saved", systemImage: "checkmark.circle.fill")
                                .foregroundStyle(.green)
                                .font(.caption)
                        }

                        Button {
                            Task {
                                await store.saveTemplate(name: name, content: editContent)
                                saved = true
                            }
                        } label: {
                            Label("Save", systemImage: "square.and.arrow.down")
                        }
                        .buttonStyle(.borderedProminent)
                    }

                    Text("Use {{TASK}}, {{PROJECT_PATH}}, {{CLAUDE_PLAN}}, {{KIMI_ALT}}, {{GEMINI_REVIEW}} as placeholders.")
                        .font(.caption)
                        .foregroundStyle(.secondary)

                    TextEditor(text: $editContent)
                        .font(.system(.body, design: .monospaced))
                        .scrollContentBackground(.hidden)
                        .padding(8)
                        .background(.background, in: RoundedRectangle(cornerRadius: 8))
                        .overlay(
                            RoundedRectangle(cornerRadius: 8)
                                .stroke(.quaternary, lineWidth: 1)
                        )
                        .onChange(of: editContent) { _, _ in saved = false }
                }
                .padding(20)
            } else {
                VStack(spacing: 8) {
                    Image(systemName: "doc.text")
                        .font(.largeTitle)
                        .foregroundStyle(.tertiary)
                    Text("Select a template to edit")
                        .foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
    }
}
