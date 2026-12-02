import CryptoKit
import Darwin
import Foundation

private let expectedSourceHash = "ffe8121483d51b45f5506add18552d8adbf8a0b768b4006b055279f82b9a551f"
private let expectedSourceSize: Int64 = 12_582_908

private struct ProbeFailure: Error {
  let reason: String
}

private func require(_ condition: Bool, _ reason: String) throws {
  guard condition else {
    throw ProbeFailure(reason: reason)
  }
}

private func digest(_ data: Data) -> String {
  SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined()
}

private func emit(_ event: String, fields: [String: Any] = [:]) throws {
  var record = fields
  record["event"] = event
  record["utc"] = ISO8601DateFormatter().string(from: Date())
  record["uptime"] = ProcessInfo.processInfo.systemUptime
  let data = try JSONSerialization.data(withJSONObject: record, options: [.sortedKeys])
  print(String(decoding: data, as: UTF8.self))
  fflush(stdout)
}

private struct SourceState: Codable {
  let dev: Int64
  let inode: UInt64
  let size: Int64
  let mtimeSec: Int64
  let mtimeNsec: Int64
  let flags: UInt32
  let isRegularFile: Bool
  let isUbiquitousItem: Bool?
  let isUploaded: Bool?
  let isUploading: Bool?
  let downloadingStatus: String?
  var dataless: Bool { flags & 0x40000000 != 0 }

  static func read(_ source: URL) throws -> SourceState {
    var status = stat()
    guard lstat(source.path, &status) == 0 else {
      throw TextFileFingerprint.posixError()
    }
    let values = try source.resourceValues(forKeys: [
      .isUbiquitousItemKey, .ubiquitousItemIsUploadedKey,
      .ubiquitousItemIsUploadingKey, .ubiquitousItemDownloadingStatusKey,
    ])
    return SourceState(
      dev: Int64(status.st_dev), inode: status.st_ino, size: status.st_size,
      mtimeSec: Int64(status.st_mtimespec.tv_sec), mtimeNsec: Int64(status.st_mtimespec.tv_nsec),
      flags: status.st_flags, isRegularFile: status.st_mode & S_IFMT == S_IFREG,
      isUbiquitousItem: values.isUbiquitousItem, isUploaded: values.ubiquitousItemIsUploaded,
      isUploading: values.ubiquitousItemIsUploading,
      downloadingStatus: values.ubiquitousItemDownloadingStatus?.rawValue
    )
  }

  func matchesIdentity(of initial: SourceState) -> Bool {
    isRegularFile && dev == initial.dev && inode == initial.inode && size == initial.size
      && mtimeSec == initial.mtimeSec && mtimeNsec == initial.mtimeNsec
  }

  func record() throws -> [String: Any] {
    var result = try JSONSerialization.jsonObject(with: JSONEncoder().encode(self)) as? [String: Any] ?? [:]
    result["dataless"] = dataless
    return result
  }
}

/// Callback fields are confined to the production service's serial worker.
/// The async caller inspects them only after convert() has returned.
private final class Stage: @unchecked Sendable {
  var directory: URL?
  var processed: UInt64 = 0
  var paused = false
}

@main enum Probe {
  static func main() async {
    do {
      try await run()
    } catch {
      let cocoa = error as NSError
      var fields: [String: Any] = ["domain": cocoa.domain, "code": cocoa.code,
                                   "description": cocoa.localizedDescription]
      if let failure = error as? ProbeFailure {
        fields["domain"] = "Probe.SourceOrPhaseRejected"
        fields["description"] = failure.reason
      }
      try? emit("fatal", fields: fields)
      exit(2)
    }
  }

  /// Recheck physical identity around a full content read. No source writes.
  private static func verifySource(_ source: URL, original: URL, identity: URL) throws -> SourceState {
    let initial = try JSONDecoder().decode(SourceState.self, from: Data(contentsOf: identity))
    let before = try SourceState.read(source)
    try require(before.matchesIdentity(of: initial), "Source path identity changed before reading")
    try require(before.size == expectedSourceSize, "Wrong synthetic source size")
    let reference = try Data(contentsOf: original)
    try require(digest(reference) == expectedSourceHash, "Wrong local original")
    let actual = try Data(contentsOf: source)
    try require(actual == reference, "Source contents changed")
    let after = try SourceState.read(source)
    try require(after.matchesIdentity(of: initial), "Source path identity changed after reading")
    return after
  }

  private static func requireActivePause(in root: URL) throws {
    let marker = try JSONSerialization.jsonObject(with: Data(contentsOf: root.appendingPathComponent("paused.json")))
    guard let values = marker as? [String: Any],
          let process = values["worker_pid"] as? Int,
          let deadline = values["pause_deadline"] as? Double,
          let inputBytes = values["read_input_bytes"] as? Int,
          let outputBytes = values["stage_bytes"] as? Int else {
      throw ProbeFailure(reason: "Invalid pause marker")
    }
    try require(process > 0 && process <= Int(pid_t.max) && process != Int(getpid()) && kill(pid_t(process), 0) == 0,
                "Paused worker is not alive")
    try require(inputBytes > 0 && outputBytes > 0, "Worker has not written a body")
    try require(ProcessInfo.processInfo.systemUptime < deadline, "Pause deadline elapsed")
    try require(!FileManager.default.fileExists(atPath: root.appendingPathComponent("release").path),
                "Pause was already released")
  }

  private static func requestEviction(_ arguments: [String], source: URL) throws {
    try require(arguments.count == 6 || arguments.count == 7, "evict requires original, accepted identity and phase")
    let identityURL = URL(fileURLWithPath: arguments[4])
    let identityData = try Data(contentsOf: identityURL)
    let initial = try JSONDecoder().decode(SourceState.self, from: identityData)
    let accepted = try JSONSerialization.jsonObject(with: identityData) as? [String: Any]
    try require(accepted?["acceptedContentSHA256"] as? String == expectedSourceHash,
                "No accepted initial content identity")
    try require(accepted?["acceptedSourcePath"] as? String == source.standardizedFileURL.path,
                "Requested source is not the accepted path")
    let phase = arguments[5]
    let state: SourceState
    if phase == "active" {
      try require(arguments.count == 7, "Active request requires a pause directory")
      // Preserve the original experiment: metadata only while the production
      // descriptor is paused. Initial full validation happened before its start.
      state = try SourceState.read(source)
      try require(state.matchesIdentity(of: initial) && state.size == expectedSourceSize,
                  "Source path identity changed while paused")
    } else {
      try require(phase == "restore" && arguments.count == 6, "Unknown eviction phase")
      state = try verifySource(source, original: URL(fileURLWithPath: arguments[3]), identity: identityURL)
    }
    let finalState = try SourceState.read(source)
    try require(finalState.matchesIdentity(of: initial) && finalState.matchesIdentity(of: state),
                "Source identity changed before eviction")
    if phase == "active" {
      try requireActivePause(in: URL(fileURLWithPath: arguments[6]))
    }
    try require(finalState.isUbiquitousItem == true && finalState.isUploaded == true
                  && finalState.isUploading == false, "Source is not confirmed uploaded and idle")
    // Restore validation closed its extra read handle before this URL-based API.
    try emit("evict-start", fields: ["accepted_source_sha256": expectedSourceHash,
                                    "inode": finalState.inode, "phase": phase,
                                    "verification": phase == "active" ? "accepted-content-and-current-metadata" : "full-content-and-current-metadata"])
    try FileManager.default.evictUbiquitousItem(at: source)
    try emit("evict-returned")
  }

  private static func run() async throws {
    let arguments = CommandLine.arguments
    try require(arguments.count >= 3, "Missing mode or source")
    let mode = arguments[1]
    let source = URL(fileURLWithPath: arguments[2])
    if mode == "state" {
      try emit("state", fields: SourceState.read(source).record())
      return
    }
    if mode == "evict" {
      try requestEviction(arguments, source: source)
      return
    }
    if mode == "validate" {
      try require(arguments.count == 5, "validate requires original and accepted identity")
      _ = try verifySource(source, original: URL(fileURLWithPath: arguments[3]),
                           identity: URL(fileURLWithPath: arguments[4]))
      try emit("validated", fields: ["bytes": expectedSourceSize, "sha256": expectedSourceHash])
      return
    }
    try require(arguments.count == 4 && (mode == "paused" || mode == "normal"), "Unknown worker mode")
    try await convert(source: source, root: URL(fileURLWithPath: arguments[3]), pause: mode == "paused")
  }

  private static func pauseAfterWrittenBody(_ stage: Stage, root: URL, recovery: URL) throws {
    guard !stage.paused, stage.processed > 0, let directory = stage.directory else {
      return
    }
    let items = try FileManager.default.contentsOfDirectory(at: directory, includingPropertiesForKeys: nil)
    try require(items.count == 1, "Expected one private staging file")
    let bytes = try Data(contentsOf: items[0])
    guard !bytes.isEmpty else {
      return
    }
    stage.paused = true
    let pausedAt = ProcessInfo.processInfo.systemUptime
    let deadline = pausedAt + 90
    let record: [String: Any] = [
      "worker_pid": Int(getpid()), "pause_deadline": deadline,
      "read_input_bytes": stage.processed, "stage_path": items[0].path,
      "stage_bytes": bytes.count, "stage_sha256": digest(bytes),
      "pending_receipts": try FileConversionRecovery.pending(in: recovery).count,
      "receipt_files": try FileManager.default.contentsOfDirectory(atPath: recovery.path).count,
      "utc": ISO8601DateFormatter().string(from: Date()), "uptime": pausedAt,
    ]
    let data = try JSONSerialization.data(withJSONObject: record, options: [.sortedKeys])
    try data.write(to: root.appendingPathComponent("paused.json"), options: .atomic)
    try emit("paused", fields: record)
    while !FileManager.default.fileExists(atPath: root.appendingPathComponent("release").path) {
      try require(ProcessInfo.processInfo.systemUptime < deadline, "Conversion gate timed out")
      Thread.sleep(forTimeInterval: 0.05)
    }
    try emit("released")
  }

  private static func convert(source: URL, root: URL, pause: Bool) async throws {
    let mode = pause ? "paused" : "normal"
    let output = root.appendingPathComponent(mode + "-output.txt")
    let recovery = root.appendingPathComponent("recovery")
    let stage = Stage()
    try emit("prepare-start")
    guard case let .largeFile(file) = try await TextFileService.prepare(source) else {
      throw ProbeFailure(reason: "Expected a large synthetic file")
    }
    try emit("prepared", fields: ["input_bytes": file.byteCount, "fingerprint": String(describing: file.fingerprint)])
    let result: Swift.Result<StreamingTextFileService.Result, Error>
    do {
      let converted = try await StreamingTextFileService.convert(
        source: file, destination: output, configuration: .s2t,
        progress: { processed, _ in stage.processed = processed }, recoveryDirectory: recovery,
        hooks: .init(temporaryDirectoryCreated: { stage.directory = $0 }, beforeRead: {
          if pause {
            try pauseAfterWrittenBody(stage, root: root, recovery: recovery)
          }
        })
      )
      result = .success(converted)
    } catch {
      result = .failure(error)
    }
    var fields: [String: Any] = ["pending_receipts": try FileConversionRecovery.pending(in: recovery).count]
    if let directory = stage.directory {
      fields["stage_directory"] = directory.path
      fields["stage_exists"] = FileManager.default.fileExists(atPath: directory.path)
    }
    if FileManager.default.fileExists(atPath: output.path) {
      let bytes = try Data(contentsOf: output)
      fields["output_bytes"] = bytes.count
      fields["output_sha256"] = digest(bytes)
    }
    switch result {
    case let .success(converted):
      fields["result"] = "success"
      fields["read_input_bytes"] = converted.inputBytes
      fields["written_output_bytes"] = converted.outputBytes
    case let .failure(error):
      let cocoa = error as NSError
      fields["result"] = "failure"
      fields["error_domain"] = cocoa.domain
      fields["error_code"] = cocoa.code
      fields["error"] = String(describing: error)
    }
    try emit("finished", fields: fields)
  }
}
