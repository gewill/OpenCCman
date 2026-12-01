import Foundation
@main enum Probe {
 static func main() async throws {
  let args = CommandLine.arguments
  let url = { (i: Int) in URL(fileURLWithPath: args[i]) }
  let mark = url(3).appendingPathComponent("ready")
  let resume = url(3).appendingPathComponent("resume")
  do {
   _ = try await StreamingTextFileService.convert(source: OpenedTextFile(url: url(1)), destination: url(2), configuration: .s2t, progress: { bytes, total in
    if bytes >= 1048576 && bytes < total && !FileManager.default.fileExists(atPath: mark.path) {
      try! Data(String(bytes).utf8).write(to: mark, options: .atomic)
      let limit = Date().addingTimeInterval(40)
      while !FileManager.default.fileExists(atPath: resume.path) && Date() < limit { Thread.sleep(forTimeInterval: 0.05) }
    }
   },hooks:.init(temporaryDirectoryCreated:{ u in try! Data(u.path.utf8).write(to:url(3).appendingPathComponent("stage")) }))
   print("converted")
  } catch { print("conversion failed:",error); exit(2) }
 }
}
