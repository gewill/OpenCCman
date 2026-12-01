import SwiftUI
import SwiftUIRouter

struct ConversionHistoryScene: View {
  @EnvironmentObject private var model: HomeViewModel
  @EnvironmentObject private var navigator: Navigator
  @ObservedObject private var history = ConversionHistory.shared
  @State private var action: Action?

  private enum Action: Identifiable {
    case clear, delete(UUID), restore(UUID)
    var id: String {
      switch self {
      case .clear: return "clear"
      case let .delete(id): return "delete-\(id)"
      case let .restore(id): return "restore-\(id)"
      }
    }
  }

  var body: some View {
    VStack(spacing: Constant.padding) {
      #if os(macOS)
      SceneHeader("history_title").padding(.top, Constant.padding)
      #endif
      ScrollView {
        LazyVStack(alignment: .leading, spacing: Constant.padding) {
          Toggle("history_enable", isOn: Binding(get: { history.enabled }, set: history.setEnabled))
          Text("history_policy").appFont(.caption).fixedSize(horizontal: false, vertical: true)
          if history.unavailable {
            Text("history_unavailable")
            Button("history_retry") { history.refresh() }.appNeumorphicButtonStyle(Capsule())
          } else if history.entries.isEmpty {
            Text("history_empty").foregroundColor(.secondary)
          }
          if !history.entries.isEmpty || history.unavailable {
            Button("history_clear") { action = .clear }.appNeumorphicButtonStyle(Capsule())
          }
          ForEach(history.entries) { entry in
            Divider()
            Text(entry.date.formatted(date: .abbreviated, time: .shortened)).appFont(.caption)
            Text(verbatim: entry.excerpt).lineLimit(2)
            if let config = entry.configuration {
              ConversionSummary(configuration: config)
            }
            HStack {
              Button("history_restore") {
                if model.inputText.isEmpty && model.resultText.isEmpty { restore(entry.id) }
                else { action = .restore(entry.id) }
              }
              Button("history_delete") { action = .delete(entry.id) }
            }.appNeumorphicButtonStyle(Capsule())
          }
        }.padding(Constant.padding)
      }
    }
    .background(Color.Neumorphic.main)
    .appNavigation("history_title")
    .onAppear { history.refresh() }
    .alert(item: $action) { action in
      switch action {
      case .clear:
        return Alert(title: Text("history_confirm_clear"), primaryButton: .destructive(Text("history_clear")) {
          history.clear()
        }, secondaryButton: .cancel())
      case .delete(let id):
        return Alert(title: Text("history_confirm_delete"), primaryButton: .destructive(Text("history_delete")) {
          history.remove(id)
        }, secondaryButton: .cancel())
      case .restore(let id):
        return Alert(title: Text("history_confirm_restore"), primaryButton: .default(Text("history_restore")) {
          restore(id)
        }, secondaryButton: .cancel())
      }
    }
  }

  private func restore(_ id: UUID) {
    guard let entry = history.entries.first(where: { $0.id == id }),
          entry.date.addingTimeInterval(HistoryArchive.lifetime) > Date(),
          let configuration = entry.configuration else { history.refresh(); return }
    model.restoreHistory(source: entry.source, result: entry.result, configuration: configuration)
    navigator.goBack()
  }
}
