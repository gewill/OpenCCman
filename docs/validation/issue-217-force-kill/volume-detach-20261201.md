# #217 大文件转换中途卸载磁盘映像

2026-12-01 在 Mac 上，从 v2.4 候选源码 `acaef92` 取生产 StreamingTextFileService 及其依赖，以锁定的 SwiftyOpenCC `f5ba852` 编译独立 Release 程序。使用两份分别创建的 128 MiB HFS+ 可写磁盘映像，各跑一次。每轮只把源或目标之一放在映像上。

输入是 1,700,000 行「头发干杯」加 LF（22,100,000 字节）；已有目标是 UTF-8 的 `previous output` 加 LF。开始 s2t 转换，在进度回调首次报告已处理 1,048,576 字节时暂停。控制进程核对映像路径与挂载点后强制卸载，确认挂载消失，再放行转换。待子进程返回错误后重新挂载同一映像，核对两个文件和服务记录的临时目录。

| 卸载位置 | 转换结果 | 重挂后的检查 |
| --- | --- | --- |
| 源卷 | 读取失败，底层 EBADF | 原文、已有目标哈希均与转换前一致；本地目标所在卷的临时目录已清理 |
| 目标卷 | 写入失败，底层 EIO；随后清理失败，服务返回含临时目录的 CleanupError | 原文、已有目标哈希均与转换前一致；映像上的临时目录仍有一个 1,048,534 字节的部分输出 |

两轮原文 SHA-256 均为 `49ec4e0e6176c63fc4c062db744c5a0f21cb00a92ef4c6a68ea0a3afc3128aad`，已有目标均为 `5bde00cfd459fc81a137eda5cb7e7332cd4d2954cfef9e01aa79e40af100216d`。两轮结束均卸载了本次映像。

本次观察覆盖无沙盒服务进程和逻辑卷卸载。签名 App 向用户展示的清理错误、物理拔盘、断电、文件提供方驱逐以及重连后的残留处理仍须分别验收。

## 重挂后能否定位

对同一目标卷映像先后做两次只读挂载，逐次核对卷内的临时文件、已有目标和卷外原文。两次取回的临时文件均为 1,048,534 字节，SHA-256 为 `6cdc8fb4cf4897e8437cc9b038bf531c52e6d4f69d2bba4775cac2b91a7b34b9`。逐字节对照确认它是这份稿件的 s2t 已转换正文前缀。已有目标和原文哈希均与中断前一致。

| 挂载方式 | 记录的绝对路径 | 卷内相对路径 |
| --- | --- | --- |
| 重挂到原位置 | 能找到临时目录及部分正文 | 能找到 |
| 重挂到独立空目录，原位置保持空置 | 原路径无法找到临时目录 | 从新挂载点能找到相同内容 |

候选源码中，`MacLargeFileCoordinator.presentationError` 把本地化的 Finder 清理建议和中断时的绝对目录路径传给错误界面。任务窗口仍在时由任务面板显示；窗口已关闭时调用应用级错误报告。此次复核了源码和两个重挂位置的文件状态。尚未在签名 App 的失败面板或 Finder 中操作；改挂载点后，单靠旧绝对路径不足以定位。两次只读挂载均已卸载。

### 环境与原始数据

运行环境为 arm64 macOS 27.2.1（26B131）、Xcode 27.2（27B52）。[探针源码](volume-detach/Probe.swift) 与候选提交的 ChineseConversionService、TextFileService、StreamingTextFileService、StreamingConversionPump、FileConversionPolicy 编入同一个 SwiftPM 可执行目标，以 `swift build --build-system native -c release` 编译。报告提交仅增加文档。[源卷错误](volume-detach/source.json)、[目标卷错误](volume-detach/destination.json)、[两次只读重挂结果](volume-detach/reconnect.json) 保留原始观察值。

控制进程在独立测试目录内运行以下命令。SRC、DST 是两轮各自的测试文件，CONTROL 是一直处于挂载状态的本地控制目录。只有确认 ready 文件内容为 1048576、挂载点对应本轮新建映像后才强制卸载。原始控制脚本和映像位置索引分别保存在本机证据目录 `~/Library/Application Support/Codex/ui-evidence/OpenCCman/217-detach-20261201/` 的 run.py、reconnect.py 和 workdir。

```sh
hdiutil create -size 128m -fs HFS+ -volname QA217 "$IMAGE"
hdiutil attach -nobrowse -mountpoint "$MOUNT" -plist "$IMAGE"
# 在独立终端启动 Check "$SRC" "$DST" "$CONTROL"，等待 ready。
hdiutil detach "$MOUNT" -force
touch "$CONTROL/resume"
# 等待探针退出，重挂并核对两个文件与 stage 文件所指目录。
hdiutil attach -nobrowse -mountpoint "$MOUNT" -plist "$IMAGE"
hdiutil detach "$MOUNT"
# 重挂对照时分别指定原挂载点和空的新挂载点。
hdiutil attach -readonly -nobrowse -mountpoint "$READONLY_MOUNT" -plist "$IMAGE"
hdiutil detach "$READONLY_MOUNT"
```

探针源码 SHA-256 为 `76498bb4d3f9f9e18acbe2235ccb65d9fed080efc7ba21040d4af813046a9b2b`。

Release 二进制 SHA-256 为 `7d8802aa536b4da482a6f1caed5ffb917de8b34301e5c3eb48096790f1a06063`。

## 2026-12-04 开发签名沙盒 App 与 Finder 实测

在 macOS 27.2.1、Xcode 27.2（27B52）从干净的 `ad5f04854bb7cb3ab98cc334626d712f220734af` 构建 arm64 Debug。构建时关闭自动签名，复制产物后对隔离包 `org.gewill.OpenCCman.Remount217QA` 使用 Apple Development 签名，通过严格签名验证，并读回 App Sandbox 和用户所选文件读写权限。启动参数 `-isPro YES` 仅用于这个测试进程。

1. 在原生面板导入 12,600,001 字节合成稿（「头发和干杯。」重复 700,000 次，末尾一个 LF），选择简体到 OpenCC 繁体。在专用 128 MiB APFS 磁盘映像内选择已有的 31 字节哨兵目标并确认覆盖。独立辅助进程持有该目标的文件协调写入权。
2. 强制卸载前核对映像路径与实际挂载点、协调标记、哨兵完整字节，以及恢复记录所指暂存文件的全文。暂存已等于独立构造的「頭髮和乾杯。」重复相同次数加 LF。仅强制卸载这张映像后放行协调器。任务面板报告转换停止、临时文件未能删除，并显示旧挂载位置下的临时目录。
3. 正常退出测试包，把同一映像只读挂到新的空目录，再启动。展开恢复提醒后，界面仍显示旧绝对文件路径，说明文字要求挂载点变化时使用新位置。在 Finder 的「前往文件夹」中将路径的旧挂载前缀替换为新挂载点，进入对应临时目录，看到同名 TXT。新位置的完整暂存文件与独立预期逐字节相同，目标文件仍等于原哨兵。
4. 点击关闭提醒后，界面提醒消失，容器内恢复记录数为零。再次比较暂存正文和旧目标，两者均保持原值，原稿哈希也与初始值一致。随后卸载测试映像。

本机证据目录为 `~/Library/Application Support/Codex/ui-evidence/OpenCCman/217-signed-remount-20261204-muWxzj/`。其中 `source-commit.txt`、`source-status.txt`、`build.log`、`signed-hashes.txt` 标识构建来源与产物；`attach.plist`、`reattach.plist`、`stage-relative.txt` 记录挂载位置与卷内相对路径；`fixtures.json` 与 `after-dismiss.sha256` 可对照三份文件的大小或哈希。签名身份与严格验证输出分别保存在 `signature-details.txt`、`signature-verify.txt`，复核时主程序与 dylib 的哈希均与测试前一致。界面观察见操作者文字记录 `ui-observation.txt`。本次覆盖替换已有目标前的逻辑卸载、英文提示及 Finder 手动定位。物理拔盘和分发签名包仍未验证。
