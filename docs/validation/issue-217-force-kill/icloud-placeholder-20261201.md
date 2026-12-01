# 从 iCloud 占位文件读取大稿件

2026-12-01，macOS 27.2.1（26B131）、Xcode 27.2。使用应用源码 `4a9c25f` 的 TextFileService.prepare、StreamingTextFileService.convert 和锁定的 SwiftyOpenCC `f5ba852`，编译为独立 Release 命令行程序，配置为 s2t。实际读取用户 iCloud Drive 上的一个合成 TXT，输出保存在本机。该实验覆盖服务层，未通过签名 App 的文件选择器。

文件内容为重复的「头发干杯」加 LF，共 12,582,908 字节。保留本地副本，源 SHA-256 为 `ffe8121483d51b45f5506add18552d8adbf8a0b768b4006b055279f82b9a551f`。每轮驱逐前读取 Foundation URL 资源属性，确认 isUbiquitousItem 和 ubiquitousItemIsUploaded 为 true。调用 evictUbiquitousItem 后用新 URL 重读 downloadingStatus，确认 NotDownloaded。首次读取前，文件标志同时为 dataless。

| 场景 | 结果 |
| --- | --- |
| 第一次从占位符转换 | 服务抛出 sourceChanged，未生成目标。重新读取时源已下载，转换成功。本次没有采集抛错位置或当时的文件指纹。 |
| 再次驱逐后转换，重复三次 | 三次均从 NotDownloaded 开始，分别用时 3.14、1.61、1.82 秒。第三次输出与本地副本转换及同配置整篇转换逐字节一致。诊断程序仅在大小、指纹或路径校验失败时增加打印，三次未触发。 |
| 转换中取消并重试 | 目标预置为已知文本。从 NotDownloaded 开始，首次 beforeRead 回调后约 10 ms 请求取消，程序在约 1.35 秒后返回 CancellationError。目标内容未变，系统随后报告文件为 Current。重试耗时约 0.17 秒，输出与整篇转换一致，源文件与本地原件逐字节一致。 |

合成稿结果 SHA-256 为 `d2c942e321b641a7fb95e8937e8b60c16dff607d4c25aaeb81e2bf1e2a081826`。另一次独立驱逐中，打开描述符、读首字节、读至末尾三个时刻的设备号、inode、大小和纳秒修改时间均相同。首次错误原因仍未确认，保留现有源文件变化保护。此次取消发生在 OpenCCman 的转换任务；未模拟 iCloud 服务端下载失败、断网、第三方提供方或系统掉电。结束后将测试稿恢复为 NotDownloaded。

## 现实文稿大小对照

用本地 corpus 的 `c5ce96a` 比较四份可按 UTF-8 解码的 TXT。1 MiB = 1,048,576 字节。以下数字描述这四个具体版本。

| 文稿 | 字节 | MiB |
| --- | ---: | ---: |
| 三国演义 | 1,795,281 | 1.71 |
| 水浒传 | 2,580,298 | 2.46 |
| 红楼梦 | 2,522,985 | 2.41 |
| 西游记 | 1,999,157 | 1.91 |
| 合计 | 8,897,721 | 8.49 |

《水浒传》经普通文本导入及转换服务，与直接整篇转换逐字节一致。另按表中顺序无分隔拼接四部，循环取到 12 MiB，末尾落在完整 UTF-8 字符边界，得到 12,582,912 字节的合集。生产大文件导入和转换耗时约 0.37 秒（单次本地样本），与整篇转换逐字节一致。合集输入 SHA-256 为 `5bb15d717b61f68de74825c1eefffedb83eb176223cf42376912031d8ad874a4`，输出为 `67ed1749f4f23a4496d7dca1e7020641041b58616e5b12435df138041be2a218`。小说样本全程保留在本机。原始探针、对照稿和日志存于本机证据目录 `ui-evidence/OpenCCman/217-icloud-placeholder-20261201`。
