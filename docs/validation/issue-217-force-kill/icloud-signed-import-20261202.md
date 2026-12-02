# 签名沙盒 App 从 iCloud 占位文件导入并导出

2026-12-02，macOS 27.2.1（26B131）。本轮复用开发签名沙盒 QA 包 Recovery217Review2.app，版本 2.4（30），隔离标识 `org.gewill.OpenCCman.Recovery217QA`。事后核对 `codesign --verify --deep --strict` 退出 0；权限含 App Sandbox、用户选择文件读写及网络客户端。没有重新构建，也不代表分发签名包。

| 构建身份 | SHA-256 |
| --- | --- |
| 主可执行文件 | `302ceee9102390aebf5489d76a2bddeaeec6508db84a729b209678f858d79462` |
| Debug 动态库 | `03a9bc314bf4a85ccd7cee51b5d089e9ec39cf3ca23e6d7d21ff1a3469bd797f` |

包来自此前的 [#217 恢复提示验收](recovery-notice-20261201.md)本机产物。历史记录出现过 `8dc0a34` 加当时改动和 `56d756d` 等开发签名包基线，但本轮没有找到将上述两个二进制摘要精确绑定到某个源码提交的构建清单；不以历史基线或本次文档提交代表该包的源码身份。

## 实际操作与文件核对

使用[此前同一份 iCloud 合成稿](icloud-placeholder-20261201.md)，共 12,582,908 字节，配置为简体转 OpenCC 繁体。操作现场由主任务从该 QA App 的辅助功能树观察并记录，文件状态和完整摘要另行读取核对。

| 步骤（台北时间） | 实际结果 |
| --- | --- |
| 13:43:57，进入导入前 | iCloud 属性为已上传、NotDownloaded，文件带 dataless 标志；大小 12,582,908 字节 |
| Import TXT → 系统打开面板选择该稿 → Open | 出现 Convert Large File 确认页，显示文件名、12.6 MB 和简体转 OpenCC 繁体 |
| Choose Destination… → 本机目录中的新文件 → Convert and Save | 显示 Converting File、0%，随后出现 Conversion Complete；输出文件显示 12.6 MB |
| Done | 返回空白工作区，Source 与 Result 均为空，没有把大稿装入编辑器 |
| 13:46:21，完成后核对 | 源文件状态为 Current；源 SHA-256 与原件一致，导出完整 SHA-256 与此前独立整篇转换参考一致 |
| 13:46:22，收尾 | 移除该测试稿的本机下载后，重读为 NotDownloaded、dataless，大小保持 |

源 SHA-256 为 `ffe8121483d51b45f5506add18552d8adbf8a0b768b4006b055279f82b9a551f`；本机导出为 `d2c942e321b641a7fb95e8937e8b60c16dff607d4c25aaeb81e2bf1e2a081826`。

## 证据边界

本轮补齐开发签名沙盒 App 的系统选择器导入、选择本机新目标、转换导出及返回工作区。没有分段记录文件面板、提供方下载和转换时序，真实传输／下载发生在哪一步未知；不能宣称转换开始时文件仍仅云端，也不能测得下载或转换耗时。

没有复现历史首次 `sourceChanged`，不推断其原因或宣称已修复。未覆盖 iCloud 服务端下载失败、断网、转换中驱逐、第三方提供方、覆盖已有目标、分发签名包或断电后提示。本轮没有改变网络控制或执行登录。#217 保持开放。

原始状态、摘要和现场观察保存在本机证据目录 `ui-evidence/OpenCCman/217-icloud-signed-import-20261202`，包括 pre-import.txt、after-import.txt、restore.txt、actual.sha256、baseline.sha256、entitlements.txt、host.txt、ui-observation.txt 和本轮事后读回的 build-identity.json；个人路径及测试正文不纳入仓库。
