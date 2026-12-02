# 开发签名沙盒 App：提交前强退与复启提醒

2026-12-02，macOS 27.2.1，本机磁盘。记录分支基线为 `c71fe700ed0b06a335df59c9ad990ab0a4e91146`。本次复用 12 月 1 日的 `Recovery217Review2.app`，2.4（30）Debug，隔离 Bundle ID `org.gewill.OpenCCman.Recovery217QA`；Apple Development 签名、Team `RLK76T8Y89`、App Sandbox 和用户选取文件读写 entitlement 已读回。历史同目录记录出现 `56d756d`，但没有将当前主程序及 dylib 哈希与该源码硬对应的证据，因此本次包的精确源码提交未验证。本次没有从当前分支重建，不以文档基线替代实际包来源。启动仅向测试进程传 `-isPro YES`，不涉及真实购买。

## 提交前停止点的实际证明

通过该 App 原生导入面板选择本轮新建的独立合成稿：`头发和干杯。` 重复 700,000 次再加 LF，共 12,600,001 字节。使用界面显示的 Simplified Chinese → OpenCC Traditional 配置，在保存面板选择本轮 29 字节哨兵目标，确认覆盖。独立预期为 `頭髮和乾杯。` 重复相同次数再加 LF。

启动排障中曾有未保持运行的直接启动尝试（旧 `pid` 文件的 `30876`），随后一个未带资格参数的 UI 实例 `30898` 停在 Pro 门槛、未开始转换，按精确路径核对后用 SIGTERM 退出；最终通过 `open -n --args -isPro YES` 启动本轮被强退的 `31127`。旧 `pid` 文件不是本轮强退目标，实际目标以 `kill.json` 和 sample 为准。

外部临时 Swift 程序先用 `NSFileCoordinator.coordinate(writingItemAt:options: .forReplacing)` 持有**同一目标**的协调访问，在 accessor 中保持等待；进入后写入 `held` 标记。它没有修改源稿、目标或产品代码。App 完成转换后，确认以下条件才发送 SIGKILL：

- 路径记录所指暂存为 12,600,001 字节，且逐字节等于独立预期；既有目标仍为完整哨兵。
- 13:53:06.795 开始对指定 QA PID `31127` 的两秒 `sample` 显示 `StreamingTextFileService.run` → `NSFileCoordinator coordinateWritingItemAtURL` → `_blockOnAccessClaim` → `semaphore_wait_trap`，证明其在协调 accessor／原子提交之前阻塞。
- 13:53:36.301（距采样开始约 30 秒）再次核对 PID 完整命令为指定 `Recovery217Review2.app/Contents/MacOS/OpenCCman -isPro YES`，不是正式 App 或其他进程；复核完整暂存、旧目标和协调标记后发送 SIGKILL。

## 结果

| 文件 | 强退前 SHA-256 | 强退后、复启并关闭提醒后 |
| --- | --- | --- |
| 输入，12,600,001 字节 | `a7a8027be37cb6a0e5fd79bf531de6f9110abddf7f7f7360aaad0acb7eb857cd` | 大小及哈希不变 |
| 旧目标，29 字节 | `bd435686fdf3bd6cdb971f71f57c3636a84e5aa10f0083b418c9e49790bd4357` | 大小及哈希不变 |
| 完整暂存，12,600,001 字节 | `307c99bead87d75e4c5a5ebdc076a8c3a497dfcaf64e0602257af6d552481448` | 大小及哈希不变，仍等于独立预期 |

重启同一开发签名包后，工作区出现 `Check temporary conversion file`。展开后实际显示：

```text
/Users/rxwill/Library/Containers/org.gewill.OpenCCman.Recovery217QA/Data/tmp/TemporaryItems/NSIRD_OpenCCman_4YlScA/8F696541-9BE0-46FC-BA5B-0245C7F5FE3F.txt
```

它与路径记录及实存暂存文件完全相同。界面说明关闭提醒只删除已保存路径；点击 `Dismiss this notice` 后，AX 树中的提醒与路径消失，记录 `6F5A4120-2E32-4BF3-A230-F7181B26DCC7` 已移除，临时正文仍完整。依控制脚本执行顺序，发送 SIGKILL 后才创建释放标记；没有单独记录释放动作的墙钟时间，`kill.json` 与释放标记的纳秒 mtime 另保留在结果中。外部协调器对应工具会话已回收并返回退出码 0，QA App 在复启核对后已正常 Cmd-Q 退出；本轮原稿、哨兵和选定证据保留本地。

## 证据与边界

本机证据目录：`~/Library/Application Support/Codex/ui-evidence/OpenCCman/217-recovery-20261202-before-commit/`。包含 `codesign.txt`、`codesign-verification.txt`、`Hold.swift`、`app-blocked.sample.txt`、`kill.json`、`result.json`（含独立预期哈希及字节比较）、`ui-observation.txt`（含面板步骤与采样调用）、`process-observation.txt`（启动排障与协调器退出记录） 及本轮独立稿件。没有上传媒体或原始正文。定向核对为真实签名 App 的本机提交前强退、原稿和旧目标保护、完整暂存及复启提醒；不是服务 harness 代替 App 验收。

本次不验证最低 macOS、分发签名包、断电、物理拔盘、外卷或 iCloud；没有重复 VM 强制断电。#217 其他场景与关闭条件不因本记录视为完成。只新增验收文档，未修改产品代码；未重跑 App 构建、全量测试或 UI 自动化。
