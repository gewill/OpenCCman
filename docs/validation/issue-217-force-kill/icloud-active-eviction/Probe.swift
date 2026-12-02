import Foundation
import CryptoKit
import Darwin
func hash(_ d: Data) -> String { SHA256.hash(data:d).map { String(format:"%02x",$0) }.joined() }
func emit(_ event: String, _ values: [String:Any] = [:]) {
 var d=values;d["event"]=event;d["utc"]=ISO8601DateFormatter().string(from:Date());d["uptime"]=ProcessInfo.processInfo.systemUptime
 print(String(data:try! JSONSerialization.data(withJSONObject:d,options:[.sortedKeys]),encoding:.utf8)!);fflush(stdout)
}
final class Stage: @unchecked Sendable {
 var directory:URL?;var processed:UInt64=0;var paused=false
 // These fields are confined to the service's one serial worker.
}
@main enum Probe {
 static func main() async {
  do { try await run() } catch {let e=error as NSError;emit("fatal",["domain":e.domain,"code":e.code,"description":e.localizedDescription]);exit(2)}
 }
 static func state(_ source:URL) throws {
  let v=try source.resourceValues(forKeys:[.isUbiquitousItemKey,.ubiquitousItemIsUploadedKey,.ubiquitousItemIsUploadingKey,.ubiquitousItemDownloadingStatusKey,.fileSizeKey])
  var st=stat();guard lstat(source.path,&st)==0 else {throw TextFileFingerprint.posixError()}
  emit("state",["isUbiquitousItem":v.isUbiquitousItem ?? false,"isUploaded":v.ubiquitousItemIsUploaded ?? false,"isUploading":v.ubiquitousItemIsUploading ?? false,"downloadingStatus":v.ubiquitousItemDownloadingStatus?.rawValue ?? "unknown","fileSize":v.fileSize ?? -1,"dev":Int64(st.st_dev),"inode":st.st_ino,"size":st.st_size,"flags":st.st_flags,"dataless":(st.st_flags & 0x40000000) != 0,"mtimeSec":st.st_mtimespec.tv_sec,"mtimeNsec":st.st_mtimespec.tv_nsec])
 }
 static func run() async throws {
  let args=CommandLine.arguments
  guard args.count >= 3 else { throw NSError(domain:"Probe.Arguments",code:1) }
  let mode=args[1], source=URL(fileURLWithPath:args[2])
  if mode=="state" { try state(source); return }
  if mode=="evict" {
   let v=try source.resourceValues(forKeys:[.isUbiquitousItemKey,.ubiquitousItemIsUploadedKey,.ubiquitousItemIsUploadingKey])
   guard v.isUbiquitousItem==true,v.ubiquitousItemIsUploaded==true,v.ubiquitousItemIsUploading != true else {throw NSError(domain:"Probe.NotUploadedCloudFile",code:1)}
   emit("evict-start");try FileManager.default.evictUbiquitousItem(at:source);emit("evict-returned");return
  }
  guard args.count==4 else { throw NSError(domain:"Probe.Arguments",code:2) }
  if mode=="validate" {
   let expected=try Data(contentsOf:URL(fileURLWithPath:args[3])),actual=try Data(contentsOf:source)
   guard expected==actual else {throw NSError(domain:"Probe.SourceMismatch",code:1)}
   emit("validated",["bytes":actual.count,"sha256":hash(actual)]);return
  }
  guard mode=="paused" || mode=="normal" else {throw NSError(domain:"Probe.Mode",code:1)}
  let root=URL(fileURLWithPath:args[3]);let output=root.appendingPathComponent(mode+"-output.txt");let recovery=root.appendingPathComponent("recovery")
  let stage=Stage();emit("prepare-start")
  guard case let .largeFile(file)=try await TextFileService.prepare(source) else {throw CocoaError(.fileReadUnknown)}
  emit("prepared",["input_bytes":file.byteCount,"fingerprint":String(describing:file.fingerprint)])
  let result: Swift.Result<StreamingTextFileService.Result,Error>
  do {
   let r=try await StreamingTextFileService.convert(source:file,destination:output,configuration:.s2t,progress:{processed,_ in stage.processed=processed},recoveryDirectory:recovery,hooks:.init(temporaryDirectoryCreated:{stage.directory=$0},beforeRead:{
    guard mode=="paused",!stage.paused,stage.processed>0,let directory=stage.directory else {return}
    let items=try FileManager.default.contentsOfDirectory(at:directory,includingPropertiesForKeys:nil);guard items.count==1 else {throw CocoaError(.fileReadUnknown)}
    let bytes=try Data(contentsOf:items[0]);guard !bytes.isEmpty else {return};stage.paused=true
    let record:[String:Any]=["read_input_bytes":stage.processed,"stage_path":items[0].path,"stage_bytes":bytes.count,"stage_sha256":hash(bytes),"pending_receipts":try FileConversionRecovery.pending(in:recovery).count,"receipt_files":try FileManager.default.contentsOfDirectory(atPath:recovery.path).count,"utc":ISO8601DateFormatter().string(from:Date()),"uptime":ProcessInfo.processInfo.systemUptime]
    try JSONSerialization.data(withJSONObject:record,options:[.sortedKeys]).write(to:root.appendingPathComponent("paused.json"),options:.atomic);emit("paused",record)
    let deadline=ProcessInfo.processInfo.systemUptime+90
    while !FileManager.default.fileExists(atPath:root.appendingPathComponent("release").path) {
     guard ProcessInfo.processInfo.systemUptime<deadline else {throw NSError(domain:"Probe.GateTimeout",code:1)}
     Thread.sleep(forTimeInterval:0.05)
    }
    emit("released")
   }));result = .success(r)
  } catch {result = .failure(error)}
  var d:[String:Any]=["pending_receipts":try FileConversionRecovery.pending(in:recovery).count]
  if let dir=stage.directory {d["stage_directory"]=dir.path;d["stage_exists"]=FileManager.default.fileExists(atPath:dir.path)}
  if FileManager.default.fileExists(atPath:output.path) {let bytes=try Data(contentsOf:output);d["output_bytes"]=bytes.count;d["output_sha256"]=hash(bytes)}
  switch result {case let .success(r):d["result"]="success";d["read_input_bytes"]=r.inputBytes;d["written_output_bytes"]=r.outputBytes
   case let .failure(error):let e=error as NSError;d["result"]="failure";d["error_domain"]=e.domain;d["error_code"]=e.code;d["error"]=String(describing:error)}
  emit("finished",d)
 }
}
