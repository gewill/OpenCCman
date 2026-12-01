#if os(macOS)
import Darwin
import Foundation

/// Receipts live in the app container. Only the receipt is ever removed here.
enum FileConversionRecovery {
  static func directory() throws -> URL {
    let support = try FileManager.default.url(for: .applicationSupportDirectory, in: .userDomainMask,
                                               appropriateFor: nil, create: false)
    return support.appendingPathComponent(Bundle.main.bundleIdentifier ?? "OpenCCman")
      .appendingPathComponent("InterruptedFileConversions", isDirectory: true)
  }

  struct Notice: Identifiable, Equatable {
    let id: URL
    let temporaryPath: String

    func acknowledge() throws {
      do { try FileManager.default.removeItem(at: id) }
      catch let error as CocoaError where error.code == .fileNoSuchFile { }
    }
  }

  final class Receipt {
    private let file: FileHandle
    private let url: URL

    init(in directory: URL, temporaryFile: URL) throws {
      let manager = FileManager.default
      var folder = directory
      try manager.createDirectory(at: folder, withIntermediateDirectories: true,
                                  attributes: [.posixPermissions: 0o700])
      var attributes = URLResourceValues()
      attributes.isExcludedFromBackup = true
      try folder.setResourceValues(attributes)
      url = folder.appendingPathComponent(UUID().uuidString)
      // Create and lock in a single syscall: another process can see this receipt
      // only after conversion finishes or this process dies.
      let fd = Darwin.open(url.path, O_CREAT | O_EXCL | O_EXLOCK | O_WRONLY | O_CLOEXEC, 0o600)
      guard fd >= 0 else { throw POSIXError(POSIXErrorCode(rawValue: errno) ?? .EIO) }
      file = FileHandle(fileDescriptor: fd, closeOnDealloc: true)
      do {
        try file.write(contentsOf: Data(temporaryFile.path.utf8))
        try file.synchronize()
      } catch {
        finish()
        throw error
      }
    }

    func finish() {
      // A failed unlink leaves a conservative notice for the next launch.
      try? FileManager.default.removeItem(at: url)
    }
  }

  static func pending(in directory: URL) throws -> [Notice] {
    let urls: [URL]
    do { urls = try FileManager.default.contentsOfDirectory(at: directory, includingPropertiesForKeys: nil) }
    catch let error as CocoaError where error.code == .fileReadNoSuchFile { return [] }
    return try urls.sorted { $0.lastPathComponent < $1.lastPathComponent }.compactMap { url in
      guard UUID(uuidString: url.lastPathComponent) != nil else { return nil }
      let fd = Darwin.open(url.path, O_RDONLY | O_SHLOCK | O_NONBLOCK | O_NOFOLLOW | O_CLOEXEC)
      if fd < 0 {
        if errno == EWOULDBLOCK || errno == ENOENT { return nil }
        throw POSIXError(POSIXErrorCode(rawValue: errno) ?? .EIO)
      }
      let file = FileHandle(fileDescriptor: fd, closeOnDealloc: true)
      defer { try? file.close() }
      guard let data = try file.read(upToCount: Int(PATH_MAX) + 1),
            let path = String(data: data, encoding: .utf8), path.hasPrefix("/") else { return nil }
      return Notice(id: url, temporaryPath: path)
    }
  }
}
#endif
