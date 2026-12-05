// Manual macOS Services diagnostic, outside the app and CI.
import AppKit
import CryptoKit
import Foundation

private func emit(_ fields: [String: Any]) {
    let data = try! JSONSerialization.data(withJSONObject: fields, options: [.sortedKeys])
    FileHandle.standardOutput.write(data + Data([10]))
}

@MainActor
private func labels(in view: NSView) -> [String] {
    let current = (view as? NSTextField).map { [$0.stringValue] } ?? []
    return current + view.subviews.flatMap { labels(in: $0) }
}

@MainActor
private func run() throws -> Int32 {
    let arguments = Array(CommandLine.arguments.dropFirst())
    guard arguments.count == 4 else {
        FileHandle.standardError.write(Data("Usage: probe SERVICE INPUT EXPECTED FRESH_TRIAL_DIRECTORY\n".utf8))
        return 2
    }
    let service = arguments[0]
    let input = try Data(contentsOf: URL(fileURLWithPath: arguments[1]))
    let expected = try Data(contentsOf: URL(fileURLWithPath: arguments[2]))
    let trial = URL(fileURLWithPath: arguments[3], isDirectory: true)
    let observed = trial.appendingPathComponent("timeout-observed")
    let resumed = trial.appendingPathComponent("provider-resumed")
    guard let text = String(data: input, encoding: .utf8), !text.isEmpty, input != expected,
          String(data: expected, encoding: .utf8) != nil,
          !FileManager.default.fileExists(atPath: observed.path),
          !FileManager.default.fileExists(atPath: resumed.path) else { return 2 }

    _ = NSApplication.shared
    let board = NSPasteboard.withUniqueName()
    defer { board.releaseGlobally() }
    func sample(_ phase: String) {
        let value = board.string(forType: .string).map { Data($0.utf8) }
        emit(["phase": phase, "uptime": ProcessInfo.processInfo.systemUptime,
              "change_count": board.changeCount, "bytes": value.map { $0.count as Any } ?? NSNull(),
              "sha256": value.map { SHA256.hash(data: $0).map { String(format: "%02x", $0) }.joined() as Any } ?? NSNull(),
              "matches_input": value == input, "matches_expected": value == expected])
    }
    board.clearContents()
    guard board.setString(text, forType: .string) else { return 2 }
    sample("before_call")

    // The English test host may enter a modal loop inside NSPerformService.
    // Only acknowledge this caller's own timeout alert for the named service.
    var sawTimeoutAlert = false
    let timer = Timer(timeInterval: 0.05, repeats: true) { _ in
        MainActor.assumeIsolated {
            guard let content = NSApp.modalWindow?.contentView else { return }
            let messages = labels(in: content)
            guard messages.contains(where: { $0.contains(service) && $0.contains("did not respond") }) else { return }
            sawTimeoutAlert = true
            emit(["phase": "timeout_alert", "labels": messages])
            NSApp.stopModal(withCode: .alertFirstButtonReturn)
        }
    }
    RunLoop.main.add(timer, forMode: .modalPanel)
    let start = ProcessInfo.processInfo.systemUptime
    let succeeded = NSPerformService(service, board)
    timer.invalidate()
    emit(["phase": "returned", "succeeded": succeeded, "seconds": ProcessInfo.processInfo.systemUptime - start])
    guard !succeeded, sawTimeoutAlert else { return 3 }
    sample("before_resume")
    try Data().write(to: observed, options: .withoutOverwriting)
    let deadline = ProcessInfo.processInfo.systemUptime + 30
    while !FileManager.default.fileExists(atPath: resumed.path) {
        guard ProcessInfo.processInfo.systemUptime < deadline else { return 4 }
        RunLoop.main.run(until: Date().addingTimeInterval(0.05))
    }
    let origin = ProcessInfo.processInfo.systemUptime
    for seconds in [0.0, 0.2, 1.0, 3.0, 10.0] {
        let delay = origin + seconds - ProcessInfo.processInfo.systemUptime
        if delay > 0 { RunLoop.main.run(until: Date().addingTimeInterval(delay)) }
        sample("after_resume_\(seconds)")
    }
    return 0
}

do { exit(try MainActor.assumeIsolated { try run() }) }
catch {
    FileHandle.standardError.write(Data("Could not read fixtures or write the trial marker.\n".utf8))
    exit(2)
}
