import Neumorphic
import SwiftUI
import UniformTypeIdentifiers

/// "Simplified Chinese → Taiwan Standard · Taiwan Idiom", for task summaries.
struct ConversionSummary: View {
  let configuration: ConversionConfiguration

  var body: some View {
    let direction = Text(configuration.source.title.localizedStringKey) + Text(" → ")
      + Text(configuration.target.title.localizedStringKey)
    if let phrases = configuration.phraseTitle {
      direction + Text(" · ") + Text(phrases.localizedStringKey)
    } else {
      direction
    }
  }
}

struct ConversionInspector: View {
  @Environment(\.colorScheme) private var colorScheme
  @Environment(\.locale) private var locale
  @AppStorage(UserDefaultsKeys.showsConversionConfigurationName.rawValue) private var showsConfigurationName = false
  var showsPresetList = false
  @EnvironmentObject private var viewModel: HomeViewModel

  var body: some View {
    VStack(alignment: .leading, spacing: Constant.padding) {
      if showsPresetList {
        Text("Conversion Preset").appFont(.headline)
        if viewModel.selectedPreset == nil {
          Text("preset_custom")
            .appFont(.subheadline)
            .foregroundColor(.secondary)
            .accessibilityIdentifier("conversion-preset-custom")
        }
        ForEach(ConversionConfiguration.Preset.allCases) { preset in
          Button { viewModel.applyPreset(preset) } label: {
            HStack {
              Text(preset.title.localizedStringKey).fixedSize(horizontal: false, vertical: true)
              Spacer(minLength: 8)
              if viewModel.selectedPreset == preset {
                Image(systemName: "checkmark")
              }
            }
            .padding(.horizontal, 10).padding(.vertical, AppControlMetrics.contentInset).frame(minHeight: AppControlMetrics.height)
            .contentShape(Rectangle())
          }
          .buttonStyle(.plain)
          .foregroundColor(viewModel.selectedPreset == preset && colorScheme != .dark ? Color.accentColor : Color.Neumorphic.secondary)
          .accessibilityAddTraits(viewModel.selectedPreset == preset ? .isSelected : [])
        }
      } else {
        VStack(alignment: .leading, spacing: 8) {
          Text("Conversion Preset").appFont(.headline)
          Menu {
            ForEach(ConversionConfiguration.Preset.allCases) { preset in
              Button {
                viewModel.applyPreset(preset)
              } label: {
                if viewModel.selectedPreset == preset {
                  Label(preset.title.localizedStringKey, systemImage: "checkmark")
                } else {
                  Text(preset.title.localizedStringKey)
                }
              }
            }
          } label: {
            Label((viewModel.selectedPreset?.title ?? "preset_custom").localizedStringKey,
                  systemImage: "chevron.down")
          }
          .appNeumorphicButtonStyle(Capsule())
          .accessibilityLabel(Text("Conversion Preset"))
          .accessibilityValue(Text((viewModel.selectedPreset?.title ?? "preset_custom").localizedStringKey))
        }
      }
      // Source × target like the official web converter (#305). A new source keeps a
      // target it can convert to; targets without an OpenCC configuration are dimmed.
      SegmentView(title: "conversion_source", options: HomeViewModel.Standard.allCases,
                  selected: Binding(get: { viewModel.conversion.source },
                                    set: { viewModel.conversion.select(source: $0) }))
      Button(action: viewModel.swapConversion) {
        Label("conversion_swap", systemImage: "arrow.up.arrow.down")
      }
      .appNeumorphicButtonStyle(Capsule())
      .accessibilityLabel(Text("conversion_swap_accessibility"))
      .accessibilityIdentifier("conversion-swap")
      SegmentView(title: "conversion_target", options: HomeViewModel.Standard.allCases,
                  selected: $viewModel.conversion.target,
                  isEnabled: { ConversionConfiguration.accepts(source: viewModel.conversion.source, target: $0) })
      // Regional phrases exist only between Simplified Chinese and Taiwan or Hong Kong.
      SegmentView(title: "Region Idiom", options: HomeViewModel.Region.allCases,
                  selected: $viewModel.conversion.phrases,
                  label: { $0.title(for: viewModel.conversion.phraseRegion ?? .taiwan) })
        .disabled(!viewModel.conversion.offersPhrases)
      if viewModel.conversion.source == .kyujitai || viewModel.conversion.source == .shinjitai {
        Text("conversion_kanji_explanation")
          .appFont(.subheadline)
          .foregroundColor(.secondary)
      }
      if showsConfigurationName {
        Text(String(format: "conversion_configuration_name".localized(in: locale), viewModel.conversion.official.rawValue))
          .appFont(.subheadline)
          .foregroundColor(.secondary)
          .textSelection(.enabled)
          .accessibilityIdentifier("conversion-configuration-name")
      }
    }
    .neumorphicCard(RoundedRectangle(cornerRadius: Constant.cornerRadius), padding: Constant.padding)
    .launchSettle(order: 0)
  }
}

/// Each presentation owns its input and its conversion task. Dismissing it
/// cancels its task; choosing a row only changes the workspace configuration.
private struct ConfigurationPreviewRequest: Identifiable {
  let id = UUID()
  let draft: String
  let selection: NSRange?
  let revision: Int
}

private struct ConfigurationPreviewSheet: View {
  @Environment(\.dismiss) private var dismiss
  @EnvironmentObject private var viewModel: HomeViewModel
  let request: ConfigurationPreviewRequest
  @State private var rows: [ChineseConversionService.PreviewResult] = []
  @State private var failure: LocalizedStringKey?

  var body: some View {
    VStack(alignment: .leading, spacing: Constant.padding) {
      HStack {
        Text("configuration_preview_title").appFont(.headline)
        Spacer()
        Button("Done") { dismiss() }
          .appNeumorphicButtonStyle(Capsule())
      }
      if let failure {
        Text(failure).appFont(.body)
      } else if rows.isEmpty {
        ProgressView().accessibilityLabel(Text("configuration_preview_title"))
      } else {
        ScrollView {
          LazyVStack(alignment: .leading, spacing: Constant.padding) {
            ForEach(rows) { row in
              if let choice = ConversionConfiguration(official: row.configuration) {
                VStack(alignment: .leading, spacing: 8) {
                  ConversionSummary(configuration: choice).appFont(.headline)
                  Text(verbatim: row.text).appFont(.body).textSelection(.enabled)
                  Button("configuration_preview_use") {
                    guard viewModel.sourceRevision == request.revision else { dismiss(); return }
                    viewModel.conversion.applyPreview(choice)
                    dismiss()
                  }
                  .appNeumorphicButtonStyle(Capsule())
                  .accessibilityValue(Text(verbatim: row.configuration.rawValue))
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                Divider()
              }
            }
          }
        }
      }
      Spacer(minLength: 0)
    }
    .padding()
    .background(Color.Neumorphic.main)
    #if os(macOS)
      .frame(minWidth: 320, idealWidth: 480, minHeight: 320, idealHeight: 560)
    #endif
    .task {
      do {
        let results = try await ChineseConversionService.shared.preview(request.draft, selection: request.selection)
        try Task.checkCancellation()
        rows = results
      } catch is CancellationError {
        return
      } catch {
        guard !Task.isCancelled else { return }
        if case ChineseConversionService.PreviewError.inputTooLarge = error {
          failure = "configuration_preview_too_large"
        } else {
          failure = "configuration_preview_failed"
        }
      }
    }
  }
}

struct SourcePane: View {
  @EnvironmentObject private var viewModel: HomeViewModel
  @EnvironmentObject private var whatsNewWindow: WhatsNewWindowState
  @Environment(\.dynamicTypeSize) private var dynamicTypeSize
  @State private var isDropTargeted = false
  @State private var showingClearConfirmation = false
  @State private var showingImageReview = false
  @StateObject private var sourceSelection = WorkspaceSourceSelection()
  @State private var previewRequest: ConfigurationPreviewRequest?
  @FocusState private var sourceEditorFocused: Bool
  var editorHeight: CGFloat = 200
  var paneHeight: CGFloat?
  @State private var headerHeight: CGFloat = 0
  var showsConversionAction = true

  private var fileImportHint: LocalizedStringKey {
    #if os(macOS)
      if MacLargeFileCoordinator.isEnabled { return "mac_text_file_hint" }
    #else
      if MobileFileRuntime.isEnabled {
        return MobileFileRuntime.isExperimentalCapacityEnabled ? "mobile_text_file_experimental_hint" : "mobile_text_file_hint"
      }
    #endif
    return "text_file_hint"
  }

  var body: some View {
    VStack(alignment: .leading, spacing: Constant.padding) {
      VStack(alignment: .leading, spacing: Constant.padding) {
        HStack {
          Text("Source").appFont(.headline).launchHandoffTarget(.source)
          Button {
            guard let string = getClipboardString(),
                  string.isEmpty == false
            else {
              return
            }
            viewModel.replaceSource(string)
          } label: {
            Image(systemName: "doc.on.clipboard")
          }
          .appNeumorphicButtonStyle(Circle(), kind: .icon)
          .accessibilityLabel(Text("Paste Text"))

          if viewModel.canClearSource {
            Button {
              showingClearConfirmation = true
            } label: {
              Image(systemName: "trash")
            }
            .appNeumorphicButtonStyle(Circle(), kind: .icon)
            .accessibilityLabel(Text("source_clear_action"))
            .accessibilityIdentifier("source-clear")
            .help("source_clear_action")
          }

          Spacer(minLength: 0)
          if showsConversionAction && !dynamicTypeSize.isAccessibilitySize {
            ConversionAction()
          }
        }
        if showsConversionAction && dynamicTypeSize.isAccessibilitySize {
          HStack {
            Spacer(minLength: 0)
            ConversionAction()
          }
        }
        HStack {
          Button {
            whatsNewWindow.showingImporter = true
          } label: {
            Label("Import TXT", systemImage: "square.and.arrow.down")
          }
          .appNeumorphicButtonStyle(RoundedRectangle(cornerRadius: 12))
          .disabled(viewModel.isImporting)
          Button {
            showingImageReview = true
          } label: {
            Image(systemName: "text.viewfinder")
          }
          .appNeumorphicButtonStyle(Circle(), kind: .icon)
          .accessibilityLabel(Text("ocr_title"))
          .help("ocr_title")
          .disabled(viewModel.isImporting || viewModel.isLoading)
          Spacer()
          if viewModel.isImporting {
            LoadingView(width: 24, label: "Import TXT")
            Button { viewModel.cancelImport() } label: {
              Text("Cancel")
            }
            .appNeumorphicButtonStyle(RoundedRectangle(cornerRadius: 12))
          }
        }
        #if CONFIGURATION_PREVIEW_QA
        Button {
          previewRequest = ConfigurationPreviewRequest(draft: viewModel.inputText, selection: sourceSelection.range,
                                                       revision: viewModel.sourceRevision)
        } label: {
          Label("configuration_preview_title", systemImage: "list.bullet.rectangle")
        }
        .appNeumorphicButtonStyle(RoundedRectangle(cornerRadius: 12))
        .disabled(viewModel.inputText.isEmpty || viewModel.isImporting)
        #endif
        if let filename = viewModel.sourceFilename {
          Text(filename).appFont(.caption).lineLimit(1).truncationMode(.middle)
        }
        Text(fileImportHint)
          .appFont(.caption)
          .foregroundColor(.secondary)
          .fixedSize(horizontal: false, vertical: true)
          .frame(maxWidth: .infinity, alignment: .leading)
          .padding(10)
          .contentShape(Rectangle())
          .overlay(
            RoundedRectangle(cornerRadius: 10)
              .stroke(isDropTargeted ? Color.accentColor : Color.secondary.opacity(0.4),
                      style: StrokeStyle(lineWidth: 1, dash: [4]))
              .allowsHitTesting(false)
          )
          .onDrop(of: [.fileURL, .plainText], isTargeted: $isDropTargeted) { providers in
            viewModel.importDroppedItems(providers)
          }
      }
      .readSize { headerHeight = $0.height }
      ZStack(alignment: .topLeading) {
        sourceEditor
          .accessibilityIdentifier("workspace-source-editor")
          .accessibilityLabel(Text("Source"))
          .accessibilityHint(viewModel.inputText.isEmpty ? Text("source_empty_prompt") : Text(""))
          .disabled(viewModel.isImporting)
          .focused($sourceEditorFocused)
        if viewModel.inputText.isEmpty && !viewModel.isImporting {
          VStack(alignment: .leading, spacing: 8) {
            Text("source_empty_prompt")
              .appFont(.body)
              .foregroundColor(.secondary)
              .fixedSize(horizontal: false, vertical: true)
              .allowsHitTesting(false)
            if viewModel.canFillExample {
              Button("source_fill_example") { viewModel.fillExampleIfEmpty() }
                .appNeumorphicButtonStyle(Capsule())
                .accessibilityIdentifier("source-fill-example")
            }
          }
          .padding(8)
        }
      }
      .frame(maxWidth: .infinity)
      .frame(height: paneHeight.map { max(180, $0 - headerHeight - 60) } ?? editorHeight)
      .padding(Constant.padding)
      .background(
        RoundedRectangle(cornerRadius: 10)
          .stroke(Color.secondary, lineWidth: 1)
      )
    }
    .neumorphicCard(RoundedRectangle(cornerRadius: Constant.cornerRadius), padding: Constant.padding)
    .launchSettle(order: 1)
    .sheet(isPresented: $showingImageReview) {
      ImageTextReview { viewModel.replaceSource($0) }
    }
    .sheet(item: $previewRequest) { request in
      ConfigurationPreviewSheet(request: request).environmentObject(viewModel)
    }
    .onChange(of: viewModel.sourceRevision) { _ in
      showingImageReview = false
      previewRequest = nil
    }
    .alert("source_clear_title", isPresented: $showingClearConfirmation) {
      Button("Cancel", role: .cancel) {}
        .keyboardShortcut(.cancelAction)
      Button("source_clear_action", role: .destructive) {
        viewModel.clearSource()
        sourceEditorFocused = true
      }
    } message: {
      Text("source_clear_message")
    }
  }

  @ViewBuilder private var sourceEditor: some View {
    #if os(macOS)
      WorkspaceTextEditor(text: viewModel.sourceEditorText, label: "Source", sourceSelection: sourceSelection, diff: viewModel.diffDecoration(source: true),
                          readingState: viewModel.sourceReadingState)
    #else
      WorkspaceTextEditor(text: $viewModel.inputText, label: "Source", sourceSelection: sourceSelection, diff: viewModel.diffDecoration(source: true))
    #endif
  }
}

struct ResultPane: View {
  @EnvironmentObject private var viewModel: HomeViewModel
  var editorHeight: CGFloat = 200
  var paneHeight: CGFloat?
  @State private var headerHeight: CGFloat = 0
  var export: () -> Void

  var body: some View {
    VStack(alignment: .leading, spacing: Constant.padding) {
      VStack(alignment: .leading, spacing: Constant.padding) {
        HStack {
          Text("Result").appFont(.headline).launchHandoffTarget(.result)
          Button(action: {
            copyToClipboard(text: viewModel.resultText)
          }, label: {
            Image(systemName: "doc.on.doc")
          })
          .appNeumorphicButtonStyle(Circle(), kind: .icon)
          .accessibilityLabel(Text("Copy Result"))
          .disabled(viewModel.resultText.isEmpty)
          Button(action: export) {
            Image(systemName: "square.and.arrow.up")
          }
          .appNeumorphicButtonStyle(Circle(), kind: .icon)
          .accessibilityLabel(Text("Export TXT"))
          .disabled(viewModel.exportSnapshot == nil)
          Button { viewModel.showsDifferences.toggle() } label: {
            Image(systemName: "highlighter")
          }
          .appNeumorphicButtonStyle(Circle(), kind: .icon)
          .accessibilityLabel(Text(viewModel.showsDifferences ? "diff_hide" : "diff_show"))
          .accessibilityValue(Text(viewModel.showsDifferences ? "diff_on" : "diff_off"))
          .accessibilityIdentifier("workspace-diff-toggle")
          .help(viewModel.showsDifferences ? "diff_hide" : "diff_show")
          Spacer()
          if viewModel.isLoading {
            ProgressView().accessibilityLabel(Text("Convert"))
          }
        }
        if viewModel.showsDifferences { ConversionDiffControls() }
        if viewModel.resultText.isEmpty, viewModel.exportSnapshot != nil {
          Text("previous_result_available").appFont(.caption).foregroundColor(.secondary)
        }
        if viewModel.resultConfigurationChanged {
          Text("workspace_result_settings_changed").appFont(.caption).foregroundColor(.secondary)
        }
        if viewModel.resultText.isEmpty, !viewModel.isLoading {
          Text("workspace_result_empty").appFont(.caption).foregroundColor(.secondary)
        }
      }
      .readSize { headerHeight = $0.height }
      resultEditor
        .accessibilityIdentifier("workspace-result-editor")
        .accessibilityLabel(Text("Result"))
        .frame(maxWidth: .infinity, alignment: .topLeading)
        .frame(height: paneHeight.map { max(180, $0 - headerHeight - 60) } ?? editorHeight)
        .padding(Constant.padding)
        .background(
          RoundedRectangle(cornerRadius: 10)
            .stroke(Color.secondary, lineWidth: 1)
        )
    }
    .neumorphicCard(RoundedRectangle(cornerRadius: Constant.cornerRadius), padding: Constant.padding)
    .launchSettle(order: 2)
  }

  @ViewBuilder private var resultEditor: some View {
    #if os(macOS)
      WorkspaceTextEditor(text: viewModel.resultEditorText, isEditable: false,
                          label: "Result", diff: viewModel.diffDecoration(source: false), readingState: viewModel.resultReadingState)
    #else
      WorkspaceTextEditor(text: .constant(viewModel.resultText), isEditable: false, label: "Result", diff: viewModel.diffDecoration(source: false))
    #endif
  }
}

struct ConversionAction: View {
  @EnvironmentObject private var viewModel: HomeViewModel
  var body: some View {
    Group { action }.launchSettle(pop: true, order: 1)
  }

  @ViewBuilder private var action: some View {
    if viewModel.isLoading {
      Button { viewModel.cancelConversion() } label: {
        Text("Cancel")
      }
      .appNeumorphicButtonStyle(RoundedRectangle(cornerRadius: 20), kind: .primary)
    } else {
      Button(action: {
        #if os(iOS)
          UIApplication.shared.endEditing()
        #endif
        viewModel.translate()
      }, label: {
        Text("Convert")
          .appFont(.headline)
      })
      .appNeumorphicButtonStyle(RoundedRectangle(cornerRadius: 20), kind: .primary, role: .accent)
      .keyboardShortcut("t")
      .disabled(viewModel.isImporting || viewModel.inputText.isEmpty)
    }
  }
}

private struct ConversionDiffControls: View {
  @EnvironmentObject private var viewModel: HomeViewModel
  @Environment(\.locale) private var locale

  var body: some View {
    if viewModel.diffComputing {
      Text("diff_computing").appFont(.caption).accessibilityIdentifier("workspace-diff-status")
    } else if viewModel.diffTooLarge {
      Text("diff_too_large").appFont(.caption).fixedSize(horizontal: false, vertical: true)
        .accessibilityIdentifier("workspace-diff-status")
    } else if let display = viewModel.diffDisplay {
      if display.sourceRanges.isEmpty {
        Text("diff_identical").appFont(.caption).accessibilityIdentifier("workspace-diff-status")
      } else {
        HStack(alignment: .center, spacing: 8) {
          Button { viewModel.navigateDiff(by: -1) } label: { Image(systemName: "chevron.left") }
            .appNeumorphicButtonStyle(Circle(), kind: .icon)
            .accessibilityLabel(Text("diff_previous"))
            .accessibilityIdentifier("workspace-diff-previous")
          Button { viewModel.navigateDiff(by: 1) } label: { Image(systemName: "chevron.right") }
            .appNeumorphicButtonStyle(Circle(), kind: .icon)
            .accessibilityLabel(Text("diff_next"))
            .accessibilityIdentifier("workspace-diff-next")
          Text(countText(total: display.sourceRanges.count))
            .appFont(.caption).fixedSize(horizontal: false, vertical: true)
            .accessibilityIdentifier("workspace-diff-count")
        }
      }
    } else {
      Text("diff_reconvert").appFont(.caption).fixedSize(horizontal: false, vertical: true)
        .accessibilityIdentifier("workspace-diff-status")
    }
  }

  private func countText(total: Int) -> String {
    if let index = viewModel.currentDiffIndex {
      return String(format: "diff_count".localized(in: locale), index + 1, total)
    }
    return String(format: "diff_total".localized(in: locale), total)
  }
}
