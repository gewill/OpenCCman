# Mac 系统快捷指令的文本传输边界

2026-12-02 在 macOS 27.2.1（26B131）、快捷指令 10.0（5114.0.6.204）上，系统在序列化两份大文本时终止了后台执行进程。恰好 10 MiB 的样本也出现了这个问题。用户看到了通用运行错误，应用内的输入容量检查尚未执行。

## 复验条件

- 使用既有隔离捷径 `OpenCCman 2.1 Boundary QA`，从系统快捷指令编辑器点击运行。四个动作依次为读取指定路径的文件、获取文本、以 Traditional · OpenCC 转换、统计转换结果的字符数。
- 转换动作标识为 `org.gewill.OpenCCman.ConvertChineseTextIntent`。本机正式 Bundle ID 的已安装 App 为 2.4（66），路径为 `/Applications/OpenCCman.app`，可执行文件 SHA-256 为 `de766bad1950c5599a9bcfb1c3f8bdd98cedaf9902b2880fb01896949f527e0a`。短稿第一次运行时，实际调用的 PID 56956 来自该路径。本次用哈希标识被测二进制，未独立核对构建来源提交。
- 所有文件均为合成 UTF-8 文本。短稿为“头发和干杯”加一个 LF。两份大稿均由“头发和干杯”、ASCII 小写 x 填充及末尾“头发”组成，无换行。用目标字节数减去首尾共 21 字节即可得到填充数量。

| 输入字节数 | 当地时间（UTC+8） | 系统及应用实测结果 |
| ---: | --- | --- |
| 16 | 04:55:18 | OpenCCman 进入并完成 `perform()`，快捷指令下游显示 6 个字符。该计数不校验输出用字。 |
| 10,485,761 | 04:55:44 | 系统执行进程 PID 57052 在编码动作参数时终止，编辑器显示通用错误。 |
| 10,485,760 | 04:56:12 | 系统执行进程 PID 57068 在同一步骤终止，编辑器显示相同错误。 |
| 恢复为 16 | 04:56:58 | 日志再次记录 OpenCCman 进入并完成动作。随后读取界面时 Shortcuts 编辑器出现辅助功能栈崩溃，此次未确认下游计数。 |

两个失败窗口的系统日志均先指定正式 Bundle ID，再记录 `LNValue payload exceeds 10485760-byte cap` 与 `ctx=xpc`。系统日志还记录了 `NSInvalidArchiveOperationException`。两份对应的 BackgroundShortcutRunner 崩溃报告均为 `EXC_CRASH`，调用栈包含 `-[LNValue encodeWithCoder:]` 和 `-[LNParameter encodeWithCoder:]`。Shortcuts 随后记录 XPC 连接中断。两个时间段内均未观察到 OpenCCman 的动作入口日志。错误弹层均为 `There was a problem running the shortcut “OpenCCman 2.1 Boundary QA”.`。

## 判定范围

#26 的动作级回归在直接传入字符串时覆盖 UTF-8 恰好 10 MiB 和超出 1 字节的情况。上面的系统实验验证了这两份样本在跨进程传参时失败。系统限制针对序列化后的值，不能由此推算任意文本的最大可用 UTF-8 文件大小。这次没有测得系统能送达的最大值，也没有在 iPhone、iPad 或其他 macOS 版本复验该边界。本轮只用文件读出文本再传给动作。剪贴板、分享入口、系统取消、其他语言的错误界面、当前工作区是否保持原稿，以及改从 App 打开同一测试文件的路径，均未在本轮点验。

[用户说明](../../SHORTCUTS.md) · [系统快捷指令验收跟踪 #26](https://github.com/gewill/OpenCCman/issues/26) · [依赖此项的配置扩展 #308](https://github.com/gewill/OpenCCman/issues/308)
