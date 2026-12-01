import Neumorphic
import SwiftUI
import SwiftUIRouter

struct RootView: View {
  @EnvironmentObject private var navigator: Navigator
  @StateObject private var viewModel = HomeViewModel(history: .shared)
  @EnvironmentObject private var whatsNew: WhatsNewCoordinator
  @EnvironmentObject private var launchTransition: LaunchTransitionCoordinator
  @Environment(\.scenePhase) private var scenePhase
  @Environment(\.locale) private var locale
  @StateObject private var whatsNewWindow = WhatsNewWindowState()
  @State private var presentationID = UUID()
  @State private var whatsNewRelease: WhatsNewRelease?
  @State private var isVisible = false
  @State private var windowFrame: CGRect = .zero
  @AppStorage(UserDefaultsKeys.isPro.rawValue) var isPro: Bool = false
  #if os(iOS)
    @ObservedObject private var mobileFile = MobileFileRuntime.shared.coordinator
  #endif
  #if os(macOS)
    @ObservedObject private var largeFile = MacLargeFileCoordinator.shared
    @ObservedObject private var batch = MacBatchConversionCoordinator.shared
    @State private var largeFilePresentationIsActive = false
    @StateObject private var windowSizing = MainWindowSizing()
    @State private var isMainWindow = false
    @State private var windowID: ObjectIdentifier?
    @AppStorage(UserDefaultsKeys.macTextSize.rawValue) private var macTextSizeRaw = AppTextSize.standard.rawValue
  #endif

  var body: some View {
    ZStack(alignment: .bottom) {
      Color.Neumorphic.main
        .ignoresSafeArea()

      VStack(alignment: .center, spacing: Constant.padding) {
        RootRoutes()
          .environmentObject(viewModel)
          .environmentObject(whatsNewWindow)
      }
      .environment(\.launchReveal, launchReveal)
    }
    .background(Color.Neumorphic.main)
    .background(GeometryReader { proxy in
      // The launch mark is centred in the whole window, like the launch screen.
      Color.clear.onAppear {
        windowFrame = proxy.frame(in: .global)
        startLaunchTransitionIfReady(active: scenePhase == .active)
        DispatchQueue.main.asyncAfter(deadline: .now() + LaunchMotion.activationTimeout) {
          startLaunchTransitionIfReady(active: true)
        }
      }
    }.ignoresSafeArea())
    .overlayPreferenceValue(LaunchHandoffKey.self) { anchors in
      launchOverlay(anchors)
    }
    .neumorphicTheme(.openCCman)
    .onChange(of: navigator.path) { newPath in
      print("Current path:", newPath)
    }
    .sheet(item: $whatsNewRelease, onDismiss: {
      whatsNew.finish(in: presentationID)
    }) { release in
      WhatsNewView(release: release)
        .environment(\.locale, locale)
        .onAppear {
          whatsNew.didAppear(in: presentationID)
          whatsNewWindow.manualRequest = nil
        }
    }
    #if os(macOS)
    .sheet(isPresented: Binding(
      get: { largeFile.session?.owner == viewModel.windowOwnerID },
      set: { if !$0, !largeFile.isWorking { largeFile.cancel() } }
    ), onDismiss: {
      largeFilePresentationIsActive = false
      presentWhatsNewIfReady()
    }) {
      MacLargeFileTaskView(coordinator: largeFile)
        .environment(\.locale, locale)
        .onAppear { largeFilePresentationIsActive = true }
    }
    .sheet(isPresented: Binding(
      get: { batch.session?.owner == viewModel.windowOwnerID },
      set: { if !$0, !batch.isWorking { batch.cancel() } }
    ), onDismiss: {
      largeFilePresentationIsActive = false
      presentWhatsNewIfReady()
    }) {
      MacBatchConversionView(coordinator: batch)
        .environment(\.locale, locale)
        .onAppear { largeFilePresentationIsActive = true }
    }
    #endif
    #if os(iOS)
    .background(MobileFileSceneReader(owner: viewModel.windowOwnerID).frame(width: 0, height: 0))
    .sheet(isPresented: Binding(
      get: { MobileFileRuntime.isEnabled && mobileFile.presentationOwner == viewModel.windowOwnerID },
      set: { if !$0 { mobileFile.dismissPresentation() } }
    )) {
      MobileLargeFileTaskView(coordinator: mobileFile)
    }
    .onChange(of: mobileFile.phase) { phase in
      if scenePhase == .active, phase == .ready || phase == .failed || phase == .waitingForUnlock {
        _ = mobileFile.claimPresentation(viewModel.windowOwnerID)
      }
    }
    .onChange(of: scenePhase) { phase in
      if phase == .active, MobileFileRuntime.isEnabled, mobileFile.presentationOwner == nil {
        _ = mobileFile.claimPresentation(viewModel.windowOwnerID)
      }
    }
    #endif
    .onAppear {
      #if os(iOS)
      MobileFileRuntime.shared.activate()
      #if DEBUG
      MobileFileRuntime.shared.importQAFileIfRequested(into: viewModel)
      #endif
      #endif
      #if DEBUG
        if Bundle.main.bundleIdentifier == "org.gewill.OpenCCman.WhatsNewUITests",
           ProcessInfo.processInfo.arguments.contains("-qa-unread-whats-new-at-launch") {
          UserDefaults.standard.removeObject(forKey: WhatsNewCoordinator.lastPresentedVersionKey)
        }
        if Bundle.main.bundleIdentifier == "org.gewill.OpenCCman.WhatsNewUITests",
           ProcessInfo.processInfo.arguments.contains("-qa-mark-whats-new-read-at-launch") {
          // Quota fixtures must not depend on asynchronous release-note loading.
          TestNumbersPerDayManager.setQuotaForQA(
            exhausted: ProcessInfo.processInfo.arguments.contains("-qa-exhaust-quota"))
          if let release = whatsNew.release {
            UserDefaults.standard.set(release.version, forKey: WhatsNewCoordinator.lastPresentedVersionKey)
            UserDefaults.standard.removeObject(forKey: UserDefaultsKeys.lastVersionPromptedForReview.rawValue)
            if ProcessInfo.processInfo.arguments.contains("-qa-suppress-review") {
              UserDefaults.standard.set(release.version, forKey: UserDefaultsKeys.lastVersionPromptedForReview.rawValue)
            }
          }
        }
      #endif
      ConversionHistory.shared.refresh()
      isVisible = true
      presentWhatsNewIfReady()
    }
    .onChange(of: whatsNewEligibility) { eligibility in
      if !eligibility.canPresent, !whatsNew.hasAppeared, whatsNew.owner == presentationID {
        whatsNewRelease = nil
        whatsNew.finish(in: presentationID)
      }
      presentWhatsNewIfReady()
    }
    .onChange(of: whatsNew.owner) { _ in presentWhatsNewIfReady() }
    .onChange(of: scenePhase) { phase in
      if phase == .active { ConversionHistory.shared.refresh() }
      startLaunchTransitionIfReady(active: phase == .active)
    }
    .onChange(of: whatsNewWindow.manualRequest) { _ in presentWhatsNewIfReady() }
    .onDisappear {
      isVisible = false
      viewModel.cancelConversion()
      whatsNewRelease = nil
      whatsNew.finish(in: presentationID)
      #if os(macOS)
        largeFile.ownerDidClose(viewModel.windowOwnerID)
        batch.ownerDidClose(viewModel.windowOwnerID)
      #endif
    }
    #if os(macOS)
    .frame(minWidth: MainWindowGeometry.minimumContentSize.width,
           minHeight: MainWindowGeometry.minimumContentSize.height)
    .background(MainWindowReader { window in
      windowSizing.attach(to: window)
      windowID = ObjectIdentifier(window)
      isMainWindow = window.isMainWindow
      viewModel.window = window
      AppDelegate.registerReadyWindow(window)
      #if DEBUG
        viewModel.importLargeFileForQAIfRequested()
      #endif
    }.allowsHitTesting(false).accessibilityHidden(true))
    .onReceive(NotificationCenter.default.publisher(for: NSWindow.willCloseNotification)) { notification in
      guard isTargetWindow(for: notification) else { return }
      viewModel.cancelConversion()
      viewModel.cancelImport()
      largeFile.ownerDidClose(viewModel.windowOwnerID)
      batch.ownerDidClose(viewModel.windowOwnerID)
    }
    .onReceive(NotificationCenter.default.publisher(for: NSWindow.didBecomeMainNotification)) { notification in
      if isTargetWindow(for: notification) {
        isMainWindow = true
      }
    }
    .onReceive(NotificationCenter.default.publisher(for: NSWindow.didResignMainNotification)) { notification in
      if isTargetWindow(for: notification) {
        isMainWindow = false
      }
    }
    .onReceive(NotificationCenter.default.publisher(for: Notification.Name("OpenSettingsFromMenu"))) { notification in
      guard isTargetWindow(for: notification), navigator.path != "/settings" else { return }
      navigator.navigate("/settings")
    }
    .onReceive(NotificationCenter.default.publisher(for: Notification.Name("OpenProFromMenu"))) { notification in
      guard isTargetWindow(for: notification), navigator.path != "/pro" else { return }
      navigator.navigate("/pro")
    }
    .onReceive(NotificationCenter.default.publisher(for: Notification.Name("OpenBatchConversionFromMenu"))) { notification in
      guard isTargetWindow(for: notification) else { return }
      // The Pro prompt and the window's sheets belong to the home route.
      if navigator.path != "/home" { navigator.navigate("/home") }
      viewModel.chooseBatchFiles()
    }
    .onReceive(NotificationCenter.default.publisher(for: Notification.Name("OpenHelpFromMenu"))) { notification in
      guard isTargetWindow(for: notification) else { return }
      navigator.navigate("/help")
    }
    .onReceive(NotificationCenter.default.publisher(for: .textConversionServiceDidReceiveText)) { notification in
      navigateToHome(for: notification)
    }
    .onReceive(NotificationCenter.default.publisher(for: .globalShortcutDidConvertText)) { notification in
      navigateToHome(for: notification)
    }
    .onReceive(NotificationCenter.default.publisher(for: .textServiceDidReceiveText)) { notification in
      navigateToHome(for: notification)
    }
    .onReceive(NotificationCenter.default.publisher(for: .convertTextFromMenu)) { notification in
      navigateToHome(for: notification)
    }
    // Outermost, so the sheets above inherit the in-app text size with the window content.
    .environment(\.appTextSize, textSize)
    .font(AppTypography.font(.body, size: textSize))
    #endif
  }

  #if os(macOS)
    private var textSize: AppTextSize { AppTextSize(rawValue: macTextSizeRaw) ?? .standard }
  #endif

  private var whatsNewEligibility: WhatsNewEligibility {
    var active = isVisible && scenePhase == .active
    #if DEBUG
      // A headless XCUITest Simulator stays scene-inactive even while the app
      // is visible to XCTest. Keep this override confined to the QA bundle.
      if Bundle.main.bundleIdentifier == "org.gewill.OpenCCman.WhatsNewUITests",
         ProcessInfo.processInfo.arguments.contains("-qa-assume-active-for-whats-new") {
        active = isVisible
      }
    #endif
    #if os(macOS)
      active = active && isMainWindow
    #endif
    var eligibility = WhatsNewEligibility(
      isActive: active,
      isHome: navigator.path == "/home",
      isSupportedRoute: navigator.path == "/home" || navigator.path == "/settings",
      isConverting: viewModel.isLoading,
      isImporting: viewModel.isImporting,
      hasFilePanel: whatsNewWindow.showingImporter || whatsNewWindow.showingExporter,
      hasAlert: viewModel.showingProAlert || viewModel.error != nil,
      hasProSheet: whatsNewWindow.proSheetIsActive,
      hasSettingsSheet: whatsNewWindow.conversionSettingsIsActive,
      isLaunchTransitionRunning: launchReveal.isActive
    )
    #if os(macOS)
      eligibility.hasLargeFileTask = largeFile.isBusy || batch.isBusy || largeFilePresentationIsActive
    #else
      eligibility.hasLargeFileTask = MobileFileRuntime.isEnabled && (mobileFile.session != nil || mobileFile.presentationOwner != nil)
    #endif
    return eligibility
  }

  /// Start once the window has a frame and its scene is active: by then the
  /// first frame is on screen and the system is fading the launch screen out.
  /// `active` comes from the caller because an `onChange` action belongs to the
  /// previous render and would still read the old scene phase.
  private func startLaunchTransitionIfReady(active: Bool) {
    guard windowFrame != .zero, active else { return }
    launchTransition.start(window: presentationID)
  }

  private var launchReveal: LaunchReveal {
    LaunchReveal(stage: launchTransition.stage(for: presentationID), style: launchTransition.style,
                 center: CGPoint(x: windowFrame.midX, y: windowFrame.midY),
                 maxRadius: LaunchMotion.maxRadius(for: windowFrame.size))
  }

  @ViewBuilder
  private func launchOverlay(_ anchors: [LaunchHandoffTarget: Anchor<CGRect>]) -> some View {
    let reveal = launchReveal
    if reveal.isActive, reveal.style == .unpack || reveal.style == .fade {
      GeometryReader { proxy in
        LaunchTransitionOverlay(reveal: reveal, targets: anchors.mapValues { proxy[$0] })
      }
      .ignoresSafeArea()
      .allowsHitTesting(false)
      .accessibilityHidden(true)
    }
  }

  private func presentWhatsNewIfReady() {
    guard whatsNewRelease == nil else { return }
    whatsNewRelease = whatsNew.reserve(
      for: presentationID, eligibility: whatsNewEligibility,
      manually: whatsNewWindow.manualRequest != nil
    )
  }

  #if os(macOS)
    private func navigateToHome(for notification: Notification) {
      guard isTargetWindow(for: notification), navigator.path != "/home" else { return }
      navigator.navigate("/home")
    }

    private func isTargetWindow(for notification: Notification) -> Bool {
      guard let windowID,
            let targetWindow = notification.object as? NSWindow ?? NSApp.keyWindow
      else {
        return false
      }
      return ObjectIdentifier(targetWindow) == windowID
    }
  #endif
}

struct MainView_Previews: PreviewProvider {
  static var previews: some View {
    Router {
      RootView()
        .environmentObject(WhatsNewCoordinator(version: "1.3", skipAutomatic: true))
        .environmentObject(LaunchTransitionCoordinator(arguments: [], reduceMotion: false, voiceOver: false))
    }
  }
}

// MARK: - Routes

private struct RootRoutes: View {
  var body: some View {
    SwitchRoutes {
      Route("home") {
        HomeScene()
      }

      Route("history") { ConversionHistoryScene() }

      Route("help") {
        HelpScene()
      }

      Route("settings/*") {
        SettingsRoutes()
      }

      Route("pro") {
        ProScene()
      }

      Route {
        Navigate(to: "/home", replace: true)
      }
    }
  }
}

struct SettingsRoutes: View {
  var body: some View {
    SwitchRoutes {
      Route("/settings/customerCenter") {
        CustomerCenterScene()
      }

      Route("/settings/openSource") {
        OpenSourceScene()
      }

      Route("/settings/changeLanguage") {
        ChangeLanguageScene()
      }

      Route("/settings/changeAppearance") {
        ChangeColorSchemeScene()
      }

      Route("/settings/shortcut") {
        ShortcutSettingsScene()
      }

      Route("/settings") {
        SettingsScene()
      }

      Route("/settings/feedback") {
        FeedbackScene()
      }

      Route {
        SettingsScene()
      }
    }
  }
}
