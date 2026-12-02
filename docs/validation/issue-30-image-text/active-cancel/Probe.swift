import Foundation

@main
struct Probe {
  static func log(_ event: String, _ extra: [String: Any] = [:]) {
    var fields = extra
    fields["event"] = event
    fields["uptime"] = ProcessInfo.processInfo.systemUptime
    fields["time"] = Date().timeIntervalSince1970
    let data = try! JSONSerialization.data(withJSONObject: fields, options: [.sortedKeys])
    try! FileHandle.standardOutput.write(contentsOf: data + Data([10]))
  }

  static func main() async throws {
    let directory = URL(fileURLWithPath: CommandLine.arguments[1])
    let active = CommandLine.arguments.dropFirst(2).contains("active")
    log("ready", ["pid": ProcessInfo.processInfo.processIdentifier])
    // Give the external sampler time to attach. This does not alter production code.
    if active { try await Task.sleep(nanoseconds: 2_000_000_000) }
    log("start")
    let task = Task {
      try await ImageTextRecognizer.recognize(directory.appendingPathComponent("dense.png"))
    }
    let monitor: Task<Void, Error>? = active ? Task.detached {
      try await Task.sleep(nanoseconds: 700_000_000)
      log("cancel_invoked")
      task.cancel()
    } : nil
    do {
      let text = try await task.value
      log("old_succeeded", ["text": text])
    } catch {
      let error = error as NSError
      log("old_failed", ["domain": error.domain, "code": error.code])
    }
    monitor?.cancel()
    // No second request can contaminate the old request's sampled call graph.
    if active {
      let deadline = ProcessInfo.processInfo.systemUptime + 15
      while !FileManager.default.fileExists(atPath: directory.appendingPathComponent("reopen").path) {
        guard ProcessInfo.processInfo.systemUptime < deadline else {
          throw NSError(domain: "Probe.ReopenTimeout", code: 1)
        }
        try await Task.sleep(nanoseconds: 1_000_000)
      }
    }
    log("reopen_start")
    do {
      let text = try await ImageTextRecognizer.recognize(directory.appendingPathComponent("new.png"))
      log("reopen_finished", ["text": text])
    } catch {
      log("reopen_error", ["error": String(describing: error)])
    }
  }
}
