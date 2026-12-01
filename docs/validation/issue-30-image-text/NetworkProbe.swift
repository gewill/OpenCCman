import Darwin
import Foundation

/// Connect only to the harness's loopback listener. Save errno before closing the socket.
private func connectionError(port: UInt16) -> Int32 {
  let fd = socket(AF_INET, SOCK_STREAM, 0)
  guard fd >= 0 else { return errno }
  defer { close(fd) }
  var address = sockaddr_in()
  address.sin_len = UInt8(MemoryLayout<sockaddr_in>.size)
  address.sin_family = sa_family_t(AF_INET)
  address.sin_port = port.bigEndian
  address.sin_addr = in_addr(s_addr: inet_addr("127.0.0.1"))
  return withUnsafePointer(to: &address) { pointer in
    pointer.withMemoryRebound(to: sockaddr.self, capacity: 1) {
      connect(fd, $0, socklen_t(MemoryLayout<sockaddr_in>.size)) == 0 ? 0 : errno
    }
  }
}

@main
enum NetworkProbe {
  static func main() async throws {
    let args = CommandLine.arguments
    guard args.count == 3, let port = UInt16(args[1]) else {
      FileHandle.standardError.write(Data("Usage: probe <loopback-port> <image-path>\n".utf8))
      exit(64)
    }
    let status = connectionError(port: port)
    FileHandle.standardError.write(Data("loopback_errno=\(status)\n".utf8))
    let text = try await ImageTextRecognizer.recognize(URL(fileURLWithPath: args[2]))
    FileHandle.standardOutput.write(Data(text.utf8))
  }
}
