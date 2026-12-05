#if os(macOS)
import Foundation
import CryptoKit
import OpenCC
import UniformTypeIdentifiers

/// Whether the volume refuses an exclusive rename to a new name; the export
/// commit then reserves the name before renaming (#351). exFAT refuses it on
/// macOS 15 and 27, FAT32 only on later systems: macOS 15 FAT32 honors it.
private func refusesExclusiveRename(in directory: URL) throws -> Bool {
  let source = directory.appendingPathComponent("exclusive-probe-source")
  let target = directory.appendingPathComponent("exclusive-probe-target")
  try Data("probe".utf8).write(to: source)
  defer {
    try? FileManager.default.removeItem(at: source)
    try? FileManager.default.removeItem(at: target)
  }
  if renamex_np(source.path, target.path, UInt32(RENAME_EXCL)) == 0 { return false }
  let code = errno
  guard code == ENOTSUP else { throw POSIXError(POSIXErrorCode(rawValue: code) ?? .EIO) }
  return true
}

private func checkVolumeExport(in volume: URL, staging: URL) async throws {
  let directory = volume.appendingPathComponent(UUID().uuidString)
  try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: false)
  defer { try? FileManager.default.removeItem(at: directory) }
  let reservesName = try refusesExclusiveRename(in: directory)
  let input = staging.appendingPathComponent("volume-source.txt")
  let body = "鼠标里面的硅二极管坏了。\r\n"
  try Data(body.utf8).write(to: input)
  let expected = try ChineseConversionService.convertSynchronously(body, configuration: .s2t)
  for (name, replacing, exists) in [("batch.txt", false, false), ("new.txt", true, false), ("old.txt", true, true)] {
    let output = directory.appendingPathComponent(name)
    if exists { try Data("old".utf8).write(to: output) }
    _ = try await StreamingTextFileService.convert(source: OpenedTextFile(url: input),
      destination: output, configuration: .s2t, replacingExisting: replacing)
    let actual = try Data(contentsOf: output)
    precondition(actual == Data(expected.utf8))
  }
  let collision = directory.appendingPathComponent("raced.txt")
  let sentinel = Data("someone else".utf8)
  do {
    _ = try await StreamingTextFileService.convert(source: OpenedTextFile(url: input),
      destination: collision, configuration: .s2t, replacingExisting: false,
      hooks: .init(beforeCommit: { try sentinel.write(to: collision) }))
    preconditionFailure("A competing file must survive")
  } catch StreamingTextFileService.FileError.destinationChanged {}
  let staged = directory.appendingPathComponent("staged.txt")
  try Data("staged".utf8).write(to: staged)
  do {
    try StreamingTextFileService.atomicCommit(staged, to: collision, replacing: false)
    preconditionFailure("Exclusive reservation must reject an existing name")
  } catch StreamingTextFileService.FileError.destinationChanged {}
  let retained = try Data(contentsOf: staged)
  precondition(retained == Data("staged".utf8))
  if reservesName {
    // A rename that fails after the name was reserved removes the reservation.
    // A directory cannot replace the regular file that reserves the name.
    let invalidSource = directory.appendingPathComponent("source-directory")
    try FileManager.default.createDirectory(at: invalidSource, withIntermediateDirectories: false)
    let reserved = directory.appendingPathComponent("reserved.txt")
    do {
      try StreamingTextFileService.atomicCommit(invalidSource, to: reserved, replacing: false)
      preconditionFailure("Replacing a regular file with a directory must fail")
    } catch let error as POSIXError {
      precondition(error.code == .ENOTDIR || error.code == .EISDIR)
    }
    precondition(!FileManager.default.fileExists(atPath: reserved.path))
  }
  let survivor = try Data(contentsOf: collision)
  precondition(survivor == sentinel)
  let commit = reservesName ? "reserved-name commit" : "exclusive rename"
  print("PASS: new batch destination and existing destination on \(volume.path) (\(commit))")
}

func checkStreamingFiles() async throws {
  try await checkRecoveryAfterCleanupFailure()
  let directory = FileManager.default.temporaryDirectory.appendingPathComponent("OpenCCman-stream-files-\(UUID().uuidString)")
  try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
  defer { try? FileManager.default.removeItem(at: directory) }
  if let volumes = ProcessInfo.processInfo.environment["OPENCCMAN_TEST_EXPORT_VOLUMES"] {
    for volume in volumes.components(separatedBy: ":") {
      try await checkVolumeExport(in: URL(fileURLWithPath: volume), staging: directory)
    }
  }
  let input = directory.appendingPathComponent("含 空格#文稿.txt")
  let output = directory.appendingPathComponent("converted.txt")
  let preserved = Data("已有文件：不能丢失".utf8)
  let body = "\r\n头发干杯鼠标\0\0⿰木木👨‍👩‍👧‍👦e\u{301}\n\r\n"
  // Every configuration the source × target settings offer (#305).
  let configurations: [ChineseConverter.Configuration] = [
    .s2t, .t2s, .s2tw, .s2twp, .s2hk, .s2hkp, .tw2s, .tw2sp, .hk2s, .hk2sp, .t2tw, .t2hk, .tw2t, .hk2t
  ]
  for option in configurations {
    // Place phrases across actual 256 KiB file reads, including a split scalar.
    let text = String(repeating: "a", count: StreamingTextFileService.bufferBytes - 5) + body + body
    let data = Data([0xEF, 0xBB, 0xBF]) + Data(text.utf8)
    try data.write(to: input)
    try preserved.write(to: output)
    let source = try OpenedTextFile(url: input)
    let observations = FileProgressRecorder()
    let result = try await StreamingTextFileService.convert(source: source, destination: output, configuration: option) {
      observations.append($0, total: $1)
    }
    let expected = try ChineseConversionService.convertSynchronously(text, configuration: option)
    let actual = try Data(contentsOf: output)
    precondition(actual == Data(expected.utf8), "Streaming files must exactly match whole conversion in every offered configuration")
    precondition(result.inputBytes == UInt64(data.count) && result.outputBytes == UInt64(actual.count))
    precondition(observations.isMonotonic(total: UInt64(data.count)))
  }
  for bytes in [Data(), Data([0x61]), Data([0x61, 0x62]), Data([0xEF, 0xBB, 0xBF])] {
    try bytes.write(to: input)
    let result = try await StreamingTextFileService.convert(source: OpenedTextFile(url: input), destination: output, configuration: .s2t)
    let actual = try Data(contentsOf: output)
    precondition(actual == (bytes.count == 3 ? Data() : bytes))
    precondition(result.outputBytes == UInt64(actual.count))
  }

  // A real provider's file representation remains consumable after its URL dies.
  try Data(repeating: 0x61, count: TextFileService.maximumBytes + 1).write(to: input)
  let provider = NSItemProvider()
  provider.suggestedName = input.lastPathComponent
  provider.registerFileRepresentation(forTypeIdentifier: UTType.plainText.identifier, fileOptions: [], visibility: .all) { completion in
    completion(input, false, nil)
    return nil
  }
  guard case .largeFile(let prepared) = try await TextFileService.prepare(provider) else {
    preconditionFailure("A large provider file must route without loading its full body")
  }
  precondition(prepared.byteCount == UInt64(TextFileService.maximumBytes + 1))
  try FileManager.default.removeItem(at: input)
  let providerResult = try await StreamingTextFileService.convert(source: prepared, destination: output, configuration: .s2t)
  precondition(providerResult.inputBytes == UInt64(TextFileService.maximumBytes + 1))
  precondition(providerResult.outputBytes == providerResult.inputBytes)

  try Data(body.utf8).write(to: input)
  for alias in [input, directory.appendingPathComponent("hard-link.txt"), directory.appendingPathComponent("symbolic-link.txt")] {
    if alias.lastPathComponent == "hard-link.txt" { try FileManager.default.linkItem(at: input, to: alias) }
    if alias.lastPathComponent == "symbolic-link.txt" { try FileManager.default.createSymbolicLink(at: alias, withDestinationURL: input) }
    do {
      _ = try await StreamingTextFileService.convert(source: OpenedTextFile(url: input), destination: alias, configuration: .s2t)
      preconditionFailure("Source/destination aliases must be rejected")
    } catch StreamingTextFileService.FileError.sameFile {}
    try requireFileBytes(input, Data(body.utf8))
  }

  for invalid in [Data([0xFF]), Data([0xEF, 0xBB]), Data([0xED, 0xA0, 0x80]), Data([0xF0, 0x80, 0x80, 0x80])] {
    try invalid.write(to: input)
    try preserved.write(to: output)
    do {
      _ = try await StreamingTextFileService.convert(source: OpenedTextFile(url: input), destination: output, configuration: .s2t)
      preconditionFailure("Invalid UTF-8 must fail without publishing partial output")
    } catch TextFileService.FileError.invalidUTF8 {}
    try requireFileBytes(output, preserved)
  }

  for fault in [
    StreamingTextFileService.Hooks(beforeRead: { throw POSIXError(.EIO) }),
    StreamingTextFileService.Hooks(beforeWrite: { throw POSIXError(.ENOSPC) }),
    StreamingTextFileService.Hooks(beforeCommit: { throw POSIXError(.EACCES) })
  ] {
    try Data(body.utf8).write(to: input)
    try preserved.write(to: output)
    let temporaryDirectories = FileTemporaryRecorder()
    var hooks = fault
    hooks.temporaryDirectoryCreated = { temporaryDirectories.append($0) }
    do {
      _ = try await StreamingTextFileService.convert(source: OpenedTextFile(url: input), destination: output, configuration: .s2t, hooks: hooks)
      preconditionFailure("Injected read/write/commit failures must propagate")
    } catch is POSIXError {}
    try requireFileBytes(output, preserved)
    precondition(temporaryDirectories.allRemoved, "I/O failure must clean the actual replacement directory before returning")
  }

  // Cleanup failures carry both errors; never report a dirty cancellation as
  // successfully cleaned. Remove the injected residue explicitly in this test.
  try Data(body.utf8).write(to: input)
  try preserved.write(to: output)
  do {
    _ = try await StreamingTextFileService.convert(
      source: OpenedTextFile(url: input), destination: output, configuration: .s2t,
      hooks: .init(beforeWrite: { throw POSIXError(.ENOSPC) }, beforeCleanup: { throw POSIXError(.EACCES) }))
    preconditionFailure("Cleanup failure must be visible")
  } catch let error as StreamingTextFileService.CleanupError {
    precondition((error.primaryError as? POSIXError)?.code == .ENOSPC)
    precondition((error.cleanupError as? POSIXError)?.code == .EACCES)
    precondition(FileManager.default.fileExists(atPath: error.temporaryDirectory.path))
    try FileManager.default.removeItem(at: error.temporaryDirectory)
  }
  try requireFileBytes(output, preserved)

  try Data(body.utf8).write(to: input)
  let sourceChanged = try OpenedTextFile(url: input)
  try Data((body + "变化").utf8).write(to: input)
  do {
    _ = try await StreamingTextFileService.convert(source: sourceChanged, destination: output, configuration: .s2t)
    preconditionFailure("A modified source must be rejected")
  } catch TextFileService.FileError.sourceChanged {}
  try requireFileBytes(output, preserved)

  let replacedSource = try OpenedTextFile(url: input)
  try Data(body.utf8).write(to: input, options: .atomic)
  do {
    _ = try await StreamingTextFileService.convert(source: replacedSource, destination: output, configuration: .s2t)
    preconditionFailure("Replacing a still-present source path must be detected")
  } catch TextFileService.FileError.sourceChanged {}
  try requireFileBytes(output, preserved)

  let changedDestination = Data("其他窗口保存的新内容".utf8)
  do {
    _ = try await StreamingTextFileService.convert(
      source: OpenedTextFile(url: input), destination: output, configuration: .s2t,
      hooks: .init(beforeCommit: { try changedDestination.write(to: output) }))
    preconditionFailure("A changed destination must be preserved")
  } catch StreamingTextFileService.FileError.destinationChanged {}
  try requireFileBytes(output, changedDestination)

  // Cancel while the worker is paused both during I/O and immediately before
  // commit. No continuation may return while that worker still owns the files.
  for beforeCommit in [false, true] {
    try Data(body.utf8).write(to: input)
    try preserved.write(to: output)
    let gate = FileWorkerGate()
    let temporaryDirectories = FileTemporaryRecorder()
    var hooks = beforeCommit
      ? StreamingTextFileService.Hooks(beforeCommit: { gate.block() })
      : StreamingTextFileService.Hooks(beforeRead: { gate.block() })
    hooks.temporaryDirectoryCreated = { temporaryDirectories.append($0) }
    let workerHooks = hooks
    let source = try OpenedTextFile(url: input)
    let task = Task { try await StreamingTextFileService.convert(source: source, destination: output, configuration: .s2t, hooks: workerHooks) }
    await gate.waitUntilBlocked()
    task.cancel()
    try requireFileBytes(output, preserved)
    gate.release()
    do {
      _ = try await task.value
      preconditionFailure("Cancellation before commit must not publish output")
    } catch is CancellationError {}
    try requireFileBytes(output, preserved)
    precondition(temporaryDirectories.allRemoved, "Cancellation must await replacement-directory cleanup")
  }
  try await checkMacCapacityAndStorage(directory)
  print("PASS: bounded file streaming, fourteen configurations, BOM/NUL/Unicode, real provider lifetime, aliases, invalid UTF-8, I/O faults, changed files and cancellation before commit")
}

private func checkMacCapacityAndStorage(_ directory: URL) async throws {
  // A zero important-usage estimate alone must not reject a writable volume.
  // Conversely, explicit zero ordinary free space must not bypass protection.
  let capacityCases: [(Int64?, Int?, Int64?)] = [
    (100, 50, 100), (0, 50, 50), (nil, 50, 50), (-1, 50, 50),
    (0, 0, 0), (nil, 0, 0), (nil, nil, nil), (0, nil, nil),
    (0, -1, nil), (Int64.max, 0, Int64.max)
  ]
  for (important, ordinary, expected) in capacityCases {
    precondition(StreamingTextFileService.availableCapacity(importantUsage: important, ordinary: ordinary) == expected)
  }
  let source = directory.appendingPathComponent("capacity-source.txt")
  let output = directory.appendingPathComponent("capacity-output.txt")
  let preserved = Data("existing destination".utf8)
  try preserved.write(to: output)
  FileManager.default.createFile(atPath: source.path, contents: nil)
  let handle = try FileHandle(forWritingTo: source)
  defer { try? handle.close() }
  enum Stop: Error { case read }
  for size: UInt64 in [FileConversionPolicy.macMaximumBytes, 2 * 1024 * 1024 * 1024,
                      4 * 1024 * 1024 * 1024 + 1, FileConversionPolicy.macExperimentalMaximumBytes] {
    try handle.truncate(atOffset: size)
    let directories = FileTemporaryRecorder()
    do {
      _ = try await StreamingTextFileService.convert(source: OpenedTextFile(url: source), destination: output,
        configuration: .s2t, capacity: size > FileConversionPolicy.macMaximumBytes ? .experimental : .standard,
        hooks: .init(temporaryDirectoryCreated: { directories.append($0) }, beforeRead: { throw Stop.read }, availableBytes: { _ in Int64.max }))
      preconditionFailure("Stop the sparse metadata probe before reading")
    } catch Stop.read {}
    precondition(directories.allRemoved)
    try requireFileBytes(output, preserved)
  }
  for capacity in [MacFileCapacity.standard, .experimental] {
    try handle.truncate(atOffset: capacity.maximumInputBytes + 1)
    do {
      _ = try await StreamingTextFileService.convert(source: OpenedTextFile(url: source), destination: output,
        configuration: .s2t, capacity: capacity,
        hooks: .init(beforeRead: { preconditionFailure("Over-limit input must not be read") }))
      preconditionFailure("Service cannot bypass the selected capacity")
    } catch let error as StreamingTextFileService.FileError {
      precondition(error == (capacity == .standard ? .capacity : .experimentalCapacity))
    }
    try requireFileBytes(output, preserved)
  }
  // The review's exact 1 GiB input / 1.5 GiB available case. This is a sparse
  // metadata probe stopped before reading, not a complete-file performance run.
  try handle.truncate(atOffset: FileConversionPolicy.macMaximumBytes)
  for capacity in [MacFileCapacity.standard, .experimental] {
    let directories = FileTemporaryRecorder()
    do {
      _ = try await StreamingTextFileService.convert(source: OpenedTextFile(url: source), destination: output,
        configuration: .s2t, capacity: capacity,
        hooks: .init(temporaryDirectoryCreated: { directories.append($0) }, beforeRead: { throw Stop.read },
          availableBytes: { _ in 1_610_612_736 }))
      preconditionFailure("Capacity probe must stop before conversion")
    } catch Stop.read {
      precondition(capacity == .standard, "Standard task must reach reading without the doubled estimate")
    } catch StreamingTextFileService.FileError.insufficientSpace {
      precondition(capacity == .experimental, "Only experimental tasks require the doubled estimate")
    }
    precondition(directories.allRemoved)
    try requireFileBytes(output, preserved)
  }
  try handle.truncate(atOffset: FileConversionPolicy.macExperimentalMaximumBytes)
  let changed = try OpenedTextFile(url: source)
  try handle.truncate(atOffset: FileConversionPolicy.macExperimentalMaximumBytes + 1)
  do {
    _ = try await StreamingTextFileService.convert(source: changed, destination: output,
      configuration: .s2t, capacity: .experimental)
    preconditionFailure("Growth after confirmation must be rejected")
  } catch TextFileService.FileError.sourceChanged {}
  try requireFileBytes(output, preserved)
  try handle.close()

  let payload = Data(repeating: 0x61, count: 6 * 1024 * 1024)
  try payload.write(to: source)
  // Complete a real file with only 1.5x input + reserve in the injected budget.
  // The query models a false zero from important usage and positive free space.
  let constrainedSpace = StreamingTextFileService.availableCapacity(importantUsage: 0, ordinary: 73 * 1024 * 1024)
  let result = try await StreamingTextFileService.convert(source: OpenedTextFile(url: source), destination: output,
    configuration: .s2t, hooks: .init(availableBytes: { _ in constrainedSpace }))
  precondition(result.outputBytes == UInt64(payload.count))
  try requireFileBytes(output, payload)
  for capacity in [MacFileCapacity.standard, .experimental] {
    // Unknown estimates still allow I/O, including all ordinary error handling.
    _ = try await StreamingTextFileService.convert(source: OpenedTextFile(url: source), destination: output,
      configuration: .s2t, capacity: capacity, hooks: .init(availableBytes: { _ in nil }))
    try requireFileBytes(output, payload)
  }
  try preserved.write(to: output)
  let rejectedSpaces: [(MacFileCapacity, Int64?)] = [
    (.experimental, constrainedSpace),
    (.standard, StreamingTextFileService.availableCapacity(importantUsage: 0, ordinary: 0)),
    (.experimental, StreamingTextFileService.availableCapacity(importantUsage: 0, ordinary: 0))
  ]
  for (capacity, space) in rejectedSpaces {
    let directories = FileTemporaryRecorder()
    do {
      _ = try await StreamingTextFileService.convert(source: OpenedTextFile(url: source), destination: output,
        configuration: .s2t, capacity: capacity,
        hooks: .init(temporaryDirectoryCreated: { directories.append($0) }, availableBytes: { _ in space }))
      preconditionFailure("Experimental preflight and known-full volumes must fail")
    } catch StreamingTextFileService.FileError.insufficientSpace {}
    precondition(directories.allRemoved)
    try requireFileBytes(output, preserved)
  }
  for capacity in [MacFileCapacity.standard, .experimental] {
    for checksBeforeFailure in [0, capacity == .standard ? 1 : 2] {
      let space = MacSpaceBudget(checksBeforeFailure)
      let directories = FileTemporaryRecorder()
      do {
        _ = try await StreamingTextFileService.convert(source: OpenedTextFile(url: source), destination: output,
          configuration: .s2t, capacity: capacity,
          hooks: .init(temporaryDirectoryCreated: { directories.append($0) }, availableBytes: { _ in space.query() }))
        preconditionFailure("Initial and mid-conversion space loss must fail")
      } catch StreamingTextFileService.FileError.insufficientSpace {}
      precondition(space.count == checksBeforeFailure + 1)
      precondition(directories.allRemoved)
      try requireFileBytes(output, preserved)
    }
    let directories = FileTemporaryRecorder()
    do {
      _ = try await StreamingTextFileService.convert(source: OpenedTextFile(url: source), destination: output,
        configuration: .s2t, capacity: capacity,
        hooks: .init(temporaryDirectoryCreated: { directories.append($0) }, availableBytes: { _ in throw POSIXError(.EACCES) }))
      preconditionFailure("Capacity query errors must not be hidden as unknown space")
    } catch let error as POSIXError { precondition(error.code == .EACCES) }
    precondition(directories.allRemoved)
    try requireFileBytes(output, preserved)
  }
  // The default query itself must refresh; fault injection alone cannot prove it.
  let query = StreamingTextFileService.Hooks().availableBytes
  let cacheDirectory = directory.appendingPathComponent("capacity-query").standardizedFileURL
  let queue = DispatchQueue(label: "OpenCCman.mac-capacity-test")
  try queue.sync {
    try FileManager.default.createDirectory(at: cacheDirectory, withIntermediateDirectories: false)
    _ = try query(cacheDirectory)
    try FileManager.default.removeItem(at: cacheDirectory)
  }
  try queue.sync {
    do {
      _ = try query(cacheDirectory)
      throw NSError(domain: "OpenCCman.MacCapacityCache", code: 1)
    } catch let error as NSError where error.domain == NSCocoaErrorDomain && error.code == CocoaError.fileReadNoSuchFile.rawValue {}
  }
  print("PASS: Mac service standard/experimental limits, 2/4/8 GiB metadata, growth rejection, output preservation, fresh capacity and injected preflight/mid-write space loss")
  print("PASS: Mac capacity fallback, known-full/unknown/error handling, standard constrained-space conversion and experimental-only full-job preflight")
}

private final class MacSpaceBudget: @unchecked Sendable {
  private let lock = NSLock()
  private let allowed: Int
  private var calls = 0
  init(_ allowed: Int) { self.allowed = allowed }
  func query() -> Int64 {
    lock.lock(); defer { lock.unlock() }
    calls += 1
    return calls <= allowed ? Int64.max : 0
  }
  var count: Int { lock.lock(); defer { lock.unlock() }; return calls }
}

private func requireFileBytes(_ url: URL, _ expected: Data) throws {
  let actual = try Data(contentsOf: url)
  precondition(actual == expected)
}

private final class FileTemporaryRecorder: @unchecked Sendable {
  private let lock = NSLock()
  private var directories: [URL] = []
  func append(_ url: URL) {
    lock.lock()
    directories.append(url)
    lock.unlock()
  }
  var allRemoved: Bool {
    lock.lock()
    defer { lock.unlock() }
    return !directories.isEmpty && directories.allSatisfy { !FileManager.default.fileExists(atPath: $0.path) }
  }
}

private final class FileProgressRecorder: @unchecked Sendable {
  private let lock = NSLock()
  private var values: [(UInt64, UInt64)] = []
  func append(_ processed: UInt64, total: UInt64) {
    lock.lock()
    values.append((processed, total))
    lock.unlock()
  }
  func isMonotonic(total: UInt64) -> Bool {
    lock.lock()
    defer { lock.unlock() }
    return values.first?.0 == 0 && values.last?.0 == total
      && values.allSatisfy { $0.1 == total && $0.0 <= total }
      && zip(values, values.dropFirst()).allSatisfy { $0.0.0 <= $0.1.0 }
  }
}

private final class FileWorkerGate: @unchecked Sendable {
  private let lock = NSLock()
  private let semaphore = DispatchSemaphore(value: 0)
  private var entered = false
  private var continuation: CheckedContinuation<Void, Never>?

  func block() {
    lock.lock()
    guard !entered else { lock.unlock(); return }
    entered = true
    let continuation = continuation
    self.continuation = nil
    lock.unlock()
    continuation?.resume()
    semaphore.wait()
  }
  func release() { semaphore.signal() }
  func waitUntilBlocked() async {
    await withCheckedContinuation { continuation in
      lock.lock()
      let entered = entered
      if !entered { self.continuation = continuation }
      lock.unlock()
      if entered { continuation.resume() }
    }
  }
}

// Exercise actual service ownership of receipts, not just Receipt.finish(). The
// service serializes its workers; a live new receipt must coexist with an old
// unlocked failure receipt without making that failure disappear (#217).
private func checkRecoveryAfterCleanupFailure() async throws {
  let fm = FileManager.default
  let root = fm.temporaryDirectory.appendingPathComponent("OpenCCman-recovery-\(UUID().uuidString)")
  try fm.createDirectory(at: root, withIntermediateDirectories: true)
  defer { try? fm.removeItem(at: root) }
  let recovery = root.appendingPathComponent("receipts")
  let source = root.appendingPathComponent("source.txt")
  let input = Data(String(repeating: "头发和干杯。\n", count: 60_000).utf8)
  // Independent known-text oracle, including every separator.
  let expected = Data(String(repeating: "頭髮和乾杯。\n", count: 60_000).utf8)
  let sentinel = Data("existing destination must survive\n".utf8)
  try input.write(to: source)
  let failedTarget = root.appendingPathComponent("failed.txt")
  try sentinel.write(to: failedTarget)
  let failedStage = RecoveryStageObservation()
  defer { failedStage.removeDirectoryIfCreated() }
  do {
    _ = try await StreamingTextFileService.convert(
      source: OpenedTextFile(url: source), destination: failedTarget, configuration: .s2t,
      recoveryDirectory: recovery,
      hooks: .init(temporaryDirectoryCreated: { failedStage.setDirectory($0) }, beforeWrite: {
        let bytes = try failedStage.readBody()
        // beforeWrite is before the *next* write. Observing a nonempty file
        // establishes that a preceding production write really completed.
        guard !bytes.isEmpty else { return }
        try requireRecovery(bytes.count < expected.count && bytes == expected.prefix(bytes.count))
        let receiptCount = try FileManager.default.contentsOfDirectory(atPath: recovery.path).count
        try requireRecovery(receiptCount == 1)
        let pending = try FileConversionRecovery.pending(in: recovery)
        try requireRecovery(pending.isEmpty, "A live service receipt remains locked")
        failedStage.recordWrittenBody(bytes)
        throw RecoveryInjectedFault.conversion
      }, beforeCleanup: {
        let body = try failedStage.readBody()
        try requireRecovery(body == failedStage.writtenBody && !body.isEmpty)
        throw RecoveryInjectedFault.cleanup
      }))
    preconditionFailure("The injected write and cleanup failures must propagate")
  } catch let error as StreamingTextFileService.CleanupError {
    try requireRecovery(error.primaryError as? RecoveryInjectedFault == .conversion)
    try requireRecovery(error.cleanupError as? RecoveryInjectedFault == .cleanup)
    try requireRecovery(error.temporaryDirectory == failedStage.directory)
  }
  try requireFileBytes(source, input)
  try requireFileBytes(failedTarget, sentinel)
  let residual = try failedStage.readBody()
  try requireRecovery(!residual.isEmpty && residual == failedStage.writtenBody)
  let retained = try FileConversionRecovery.pending(in: recovery)
  let residualURL = try failedStage.bodyURL
  try requireRecovery(retained.count == 1, "Expected one released failure receipt, got \(retained.count)")
  // Enumeration can canonicalize /var to /private/var on macOS. Check both
  // the exact originally recorded path and the resolved file it identifies.
  let recordedBodyPath = failedStage.directory.appendingPathComponent(residualURL.lastPathComponent).path
  try requireRecovery(retained[0].temporaryPath == recordedBodyPath)
  try requireRecovery(URL(fileURLWithPath: retained[0].temporaryPath).resolvingSymlinksInPath()
                        == residualURL.resolvingSymlinksInPath())

  @Sendable func requireRetainedRecord() throws {
    let pending = try FileConversionRecovery.pending(in: recovery)
    try requireRecovery(pending == retained, "Another job must never consume the failed job's receipt")
  }
  let successfulTarget = root.appendingPathComponent("successful.txt")
  try sentinel.write(to: successfulTarget)
  let successfulStage = RecoveryStageObservation()
  defer { successfulStage.removeDirectoryIfCreated() }
  _ = try await StreamingTextFileService.convert(
    source: OpenedTextFile(url: source), destination: successfulTarget, configuration: .s2t,
    recoveryDirectory: recovery,
    hooks: .init(temporaryDirectoryCreated: { successfulStage.setDirectory($0) }, beforeCommit: {
      try requireRetainedRecord()
      let receiptCount = try FileManager.default.contentsOfDirectory(atPath: recovery.path).count
      try requireRecovery(receiptCount == 2)
      let body = try successfulStage.readBody()
      try requireRecovery(body == expected)
    }))
  try requireFileBytes(successfulTarget, expected)
  try requireRecovery(!fm.fileExists(atPath: successfulStage.directory.path))
  try requireRetainedRecord()
  try requireFileBytes(residualURL, residual)

  let cancelledTarget = root.appendingPathComponent("cancelled.txt")
  try sentinel.write(to: cancelledTarget)
  let cancelGate = FileWorkerGate()
  let cancelledStage = RecoveryStageObservation()
  defer { cancelledStage.removeDirectoryIfCreated() }
  let cancelledTask = Task {
    try await StreamingTextFileService.convert(
      source: OpenedTextFile(url: source), destination: cancelledTarget, configuration: .s2t,
      recoveryDirectory: recovery,
      hooks: .init(temporaryDirectoryCreated: { cancelledStage.setDirectory($0) }, beforeRead: {
        let bytes = try cancelledStage.readBody(allowMissing: true)
        guard !bytes.isEmpty else { return }
        try requireRecovery(bytes == expected.prefix(bytes.count))
        try requireRetainedRecord()
        let receiptCount = try FileManager.default.contentsOfDirectory(atPath: recovery.path).count
        try requireRecovery(receiptCount == 2)
        cancelledStage.recordWrittenBody(bytes)
        cancelGate.block()
      }))
  }
  await cancelGate.waitUntilBlocked()
  cancelledTask.cancel()
  cancelGate.release()
  do {
    _ = try await cancelledTask.value
    preconditionFailure("Cancellation after a real write must not commit")
  } catch is CancellationError {}
  try requireRecovery(!cancelledStage.writtenBody.isEmpty)
  try requireRecovery(!fm.fileExists(atPath: cancelledStage.directory.path))
  try requireFileBytes(source, input)
  try requireFileBytes(failedTarget, sentinel)
  try requireFileBytes(cancelledTarget, sentinel)
  try requireFileBytes(successfulTarget, expected)
  try requireFileBytes(residualURL, residual)
  try requireRetainedRecord()
  let receiptBytes = try Data(contentsOf: retained[0].id)
  try requireRecovery(receiptBytes == Data(recordedBodyPath.utf8), "The receipt stores only its staging path")
  try retained[0].acknowledge()
  let acknowledged = try FileConversionRecovery.pending(in: recovery)
  try requireRecovery(acknowledged.isEmpty)
  try requireFileBytes(residualURL, residual)
  try requireFileBytes(source, input)
  try requireFileBytes(failedTarget, sentinel)
  try requireFileBytes(cancelledTarget, sentinel)
  try requireFileBytes(successfulTarget, expected)
  func digest(_ bytes: Data) -> String { SHA256.hash(data: bytes).map { String(format: "%02x", $0) }.joined() }
  print("PASS: recovery after written-body conversion/cleanup faults; live receipt exclusion, independent success/cancel, path-only acknowledgement and byte-exact preservation")
  print("Recovery fixture SHA256: source=\(digest(input)) sentinel=\(digest(sentinel)) residual[\(residual.count)]=\(digest(residual)) full=\(digest(expected))")
}

private func requireRecovery(_ condition: Bool, _ message: String = "Recovery state mismatch", line: Int = #line) throws {
  guard condition else {
    throw NSError(domain: "OpenCCman.RecoveryRegression", code: line,
                  userInfo: [NSLocalizedDescriptionKey: "Line \(line): \(message)"])
  }
}

private enum RecoveryInjectedFault: Error { case conversion, cleanup }

/// Worker writes and async caller reads are separated by awaiting convert().
/// Lock metadata explicitly because the hook closures are Sendable.
private final class RecoveryStageObservation: @unchecked Sendable {
  private let lock = NSLock()
  private var storedDirectory: URL?
  private var storedBody = Data()
  func setDirectory(_ url: URL) { lock.lock(); storedDirectory = url; lock.unlock() }
  var directory: URL {
    lock.lock(); defer { lock.unlock() }
    return storedDirectory!
  }
  var bodyURL: URL {
    get throws {
      let files = try FileManager.default.contentsOfDirectory(at: directory, includingPropertiesForKeys: nil)
      try requireRecovery(files.count == 1)
      return files[0]
    }
  }
  func readBody(allowMissing: Bool = false) throws -> Data {
    let files = try FileManager.default.contentsOfDirectory(at: directory, includingPropertiesForKeys: nil)
    if allowMissing && files.isEmpty { return Data() }
    try requireRecovery(files.count == 1)
    return try Data(contentsOf: files[0])
  }
  func recordWrittenBody(_ bytes: Data) { lock.lock(); storedBody = bytes; lock.unlock() }
  var writtenBody: Data { lock.lock(); defer { lock.unlock() }; return storedBody }
  func removeDirectoryIfCreated() {
    lock.lock(); let directory = storedDirectory; lock.unlock()
    if let directory { try? FileManager.default.removeItem(at: directory) }
  }
}

#endif
