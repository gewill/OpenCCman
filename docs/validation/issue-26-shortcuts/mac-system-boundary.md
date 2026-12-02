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

#26 的动作级回归在直接传入字符串时覆盖 UTF-8 恰好 10 MiB 和超出 1 字节的情况。上面的系统实验验证了这两份样本在跨进程传参时失败。系统限制针对序列化后的值，不能由此推算任意文本的最大可用 UTF-8 文件大小。这次没有测得系统能送达的最大值，也没有在 iPhone、iPad 或其他 macOS 版本复验该边界。本轮只用文件读出文本再传给动作。剪贴板、分享入口、系统取消、其他语言的错误界面、当前工作区是否保持原稿，以及改从 App 打开同一测试文件的路径，均未在这轮系统快捷指令实验中点验。

## 改从 Mac App 打开相同文件（2026-12-02）

在 macOS 27.2.1 重建上述两份无换行 TXT，并校验输入摘要。下表两份原文摘要也与前次实验保存在本机的 `26-system-boundary-22x559z7/fixtures.jsonl` 一致，当时分别于 04:55:39（超限）和 04:56:08（恰好达到上限）记录。编辑器使用 2.4（30）Debug 隔离包 `org.gewill.OpenCCman.ReviewRetryQA`，可执行文件 SHA-256 为 `7bea60c92e8c735d98f68a97758ce4c5f3117acb4390035103ebad13ed606804`，实际加载的 `OpenCCman.debug.dylib` 的 SHA-256 为 `60b8cb757048be2707f7ff36f6f5f8d673a24a544d03964b86ab171005755f68`。此包复用此前的本机产物，未独立核对其源码提交。

- **恰好 10 MiB。** 从工作区选择 Import TXT，确认文件名为 `boundary-exact.txt`、预设为 Traditional · OpenCC。点击 Convert，再用 Export TXT 保存。预期由「頭髮和乾杯」、与原稿相同数量的 ASCII x 填充及末尾的「頭髮」直接构造。保存的 10,485,760 字节与预期逐字节相等。
- **超出 1 字节，免费状态。** 在同一工作区选择 `boundary-over.txt`，App 提示超过 10 MiB、最高 1 GiB 的 TXT 需要 Pro。点 Cancel 后工作区仍显示前一份文件名。再次将结果导出为另一文件，两次导出逐字节相同。
- **超出 1 字节，模拟 Pro 权益。** 从干净的 `baa60dd` 用 Xcode 27.2（27B52）构建 arm64 Debug 包 `org.gewill.OpenCCman.WhatsNewUITests`，以 `-qa-large-file-pro` 启动。经 Import TXT 选入同一超限文件，面板显示 Simplified Chinese → OpenCC Traditional，经 Choose Destination… 和 Convert and Save 完成转换。新目标的 10,485,761 字节与独立构造的预期逐字节一致，原文件也再次通过全文校验。此包可执行文件 SHA-256 为 `0828935d9883e590ce974f8a8fccd15acb0d037f5ffa119de60a86063a8792dc`，实际加载的 `OpenCCman.debug.dylib` 的 SHA-256 为 `0117b60c9e915dc71cfe73566b6b27c9b0f4bcb75d047f7c6a815abbe53f8970`。

| 文件 | 字节数 | SHA-256 |
| --- | ---: | --- |
| 恰好达到上限的原文 | 10,485,760 | `bc007160593a0f79ce32c98c6dc1ced62dfac0f66be17a687f3ffd897c4c92c3` |
| 普通编辑器的两份导出 | 10,485,760 | `e1ba09016bbace6f28260de93430017c55f64ed5834d4e7de235a1a18fd2d23e` |
| 超出 1 字节的原文 | 10,485,761 | `44d2f051b9ecc343942cc2234bceb23962f6bee3664ec9c231501f875029dc54` |
| 大文件直接转换的目标 | 10,485,761 | `d48ba3be540fb1ef0dd8d3a9de4b30948e334833e9829cd8b99027a94014d206` |

可用以下命令从固定首尾和填充量独立重建超限原文的摘要。输出先列出十六进制位数 64，再列出表中的摘要。

```sh
python3 -c 'import hashlib; b="头发和干杯".encode()+b"x"*(10485761-21)+"头发".encode(); h=hashlib.sha256(b).hexdigest(); print(len(h), h)'
```

本轮验证 Mac App 文件入口。系统快捷指令的传输错误仍按上面的实验记录。真实 Pro 购买、恢复、分发签名包及 iPhone／iPad 的文件入口未在此轮验证。

[用户说明](../../SHORTCUTS.md) · [系统快捷指令验收跟踪 #26](https://github.com/gewill/OpenCCman/issues/26) · [依赖此项的配置扩展 #308](https://github.com/gewill/OpenCCman/issues/308)
