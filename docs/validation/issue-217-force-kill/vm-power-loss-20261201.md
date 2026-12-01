# 转换提交前的 Sequoia 虚拟机断电验收

2026-12-01，在 macOS 27.2.1 主机上使用 Xcode 27.2（27B52），将 `59ed0da` 的生产流式文件转换和恢复记录代码、锁定的 SwiftyOpenCC `f5ba852` 编译为独立 Release 探针。客体使用 macOS 15 Sequoia 虚拟机的同卷 APFS 写时复制副本，启动映像为 64 GiB，客体内存为 8 GiB。测试工具通过只读虚拟磁盘交付，原稿、已有目标、临时文件和恢复记录均写在副本自己的启动卷。

## 中断和重启

1. 客体在独立测试目录中准备 20 MiB 合成稿及已有目标，检查两者 SHA-256，并执行 sync。使用 s2t 转换，在生产服务的 beforeCommit 钩子暂停，终端显示 `CC217 READY BEFORE COMMIT`。
2. 主机确认原虚拟机磁盘未打开，并核对副本磁盘的卷号、inode 和持有文件描述符的虚拟化进程。只向运行这一副本的 Virtualization.framework 客体进程发送 SIGKILL。VirtualBuddy 报告虚拟机异常停止。宿主系统和实体 SSD 持续供电。
3. 从同一 inode 的副本启动盘重启后，源文件和已有目标分别通过原 SHA-256 校验。探针记录的 TemporaryItems 子目录已不存在，恢复记录目录仍有一个 141 字节文件。针对单进程强退的旧探针要求临时文件存在，在重试前触发断言；这是测试程序的断言，未运行签名 App。

| 校验对象 | SHA-256 |
| --- | --- |
| 20 MiB 原文 | `9c209f13a67a06ef501b60a06d918fd8b4a5f2cda94cbbda943fb664c50cc290` |
| 中断前已有目标 | `cce5d3bf234e712abb2a75eec09e7b40b17441749c6d8dcadee1034c65409a21` |
| 按已知繁体片段构造的完整预期结果 | `c97e9078f30fc83df35df41d3f9657d345e227ae8746fa466ff4c5f36517a5b0` |

## 复验方法与边界

重启前在客体运行 `StreamingForceKillProbe before-commit <测试目录>`，以钩子写入的标记确认中断时点。重启后的 `after-reboot` 模式要求有且仅有一条恢复记录，记录指向之前报告的临时目录。它检查确认恢复记录前后临时文件的存在状态一致，然后重新转换，并检查恢复记录已清除。客体脚本以独立构造的预期 SHA-256 校验完整输出。

- **主机对照通过。** 原有 `normal` 模式仍严格要求临时文件存在。重新运行 [单进程强退检查](../../../scripts/probe-streaming-force-kill.py)，转换中与提交前两个用例均通过。另在独立测试目录保留恢复记录、令临时文件缺失，运行 `after-reboot` 后完整输出符合预期哈希，恢复记录数为零。
- **客体重试待核实。** 首次重启保留了旧目标和恢复记录。为装载更新后的只读测试盘，同一副本随后正常关机并再启动一次。须在原测试目录运行 `CC217Retry/Test.command`，核对原文、旧目标、重试后的完整输出及终端标记 `CC217 RETRY VERIFIED`。

该实验覆盖虚拟机在提交前非正常停机。未对实体硬盘断电，未模拟磁盘控制器写缓存丢失或正在 rename 的瞬间，也未检查签名 App 的提示界面。本机原始记录位于 `~/Library/Application Support/Codex/ui-evidence/OpenCCman/217-vm-power-loss-20261201/`。
