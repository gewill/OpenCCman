# #22：TextEdit 与 Xcode 的 10 MiB 选文转换

2026-11-28 在 Apple M4 Pro、macOS 27.2.1（26B131）实测系统「服务」菜单。提供者从 `309bfb67` 构建，使用 Xcode 27.2（27B52）、arm64 Release、原项目沙盒权限、独立 Bundle ID、端口和服务名，转换配置为默认 `s2t`。提供者在取样前已启动。宿主是 TextEdit 1.21（419）和 Xcode 27.2 的独立文本编辑窗口。逐次结果、字节数、输入／预期／实存文件 SHA-256 和测试二进制 SHA-256 见 [samples.json](samples.json)。

| 10 MiB UTF-8 选文 | 宿主 | 从发起服务到读回已替换前缀 | 保存文件对照 |
| --- | --- | --- | --- |
| LF，无行尾空格，有末尾换行 | TextEdit | 1.541、1.509、1.851 秒，中位 1.541 秒 | 3/3 与 OpenCC 逐字节一致 |
| 同上 | Xcode | 1.869、2.063、2.227 秒，中位 2.063 秒 | 3/3 逐字节一致 |
| 原始短段落语料，CRLF，行尾空格，无末尾换行 | TextEdit | 1.600 秒 | 1/1 逐字节一致 |
| 同上 | Xcode | 25.626、27.147 秒 | 两次实存完全相同。均少 98,922 个空格。末尾另有一个 CRLF，在发起服务前已存在 |
| LF 对照，保留行尾空格，有末尾换行 | Xcode | 26.774 秒 | 实存内容与对期望文件逐行移除行尾 ASCII 空格后的结果完全相同 |

**Xcode 中差异出现的时点。** 第二次 CRLF 试验在调用服务前、关闭菜单后且发出保存前分别读取同一编辑器的首段及末段。调用前，首段末尾已有「空格＋CRLF」，编辑器还已在文件末尾补入 CRLF。服务返回后，发出保存前，首段末尾的空格已消失。独立脚本对完整期望文件执行 `expected.replace(b" \r\n", b"\r\n") + b"\r\n"`（Python 字节串，CR 和 LF 为实际控制字符），所得字节与两次 Xcode 实存文件均相等。这个核对定位了用户可见的差异，尚未采集该次调用的服务输入和返回剪贴板，无法区分送入的文本、服务返回的文本、编辑器应用替换或随后整理文本各自的影响。

**复验方式**

1. 使用仓库 `scripts/generate-services-fixtures.py`、OpenCC 1.4.2 CLI 和锁定 SwiftyOpenCC 的资源，传 `--modes s2t --sizes 10485760`，取 `short-paragraphs-10485760.txt` 及对应期望文件。每次打开独立副本。
2. 无行尾空格对照使用 UTF-8 文本单元 `简体中文 軟體 软件 鼠标 滑鼠 網路 网络 内存 記憶體 里面 香港 台湾 😀 é`（最后为 e 加 U+0301）后接两个 LF。尽量重复完整单元，余处用 ASCII 小写 x 补齐，最后一字节为 LF，总长恰为 10,485,760。另用同版本 CLI 从原文生成完整期望输出。
3. 核对前台宿主的标识和测试文件，选中编辑器全部 UTF-16 范围，确认原文前缀与选区长度。打开宿主应用菜单中的「服务」，触发仅属于隔离提供者的转换项。首次 TextEdit 选区未就绪、一次菜单未列出 QA 项时均未发起服务，这些尝试未计入样本。
4. 从 AXPress 发起前以单调时钟计时，以 AX 首次读到同一编辑器前四字由「简体中文」变为「簡體中文」为终点，轮询间隔 50 ms。随后通过宿主「文件 → 保存」保存，等待落盘，比较完整文件。时间包含宿主和 AX 往返，排除选区准备、打开菜单和保存；不代表内核耗时、渲染完成或用户恢复键盘输入的精确时刻。

**范围与容量决定。** 在本机和以上宿主配置下，两种编辑器都能转换 10 MiB；在本机 Xcode 中转换并保存后，两次文件的行尾空格都少于输入文件；额外的末尾 CRLF 在调用服务前就已出现。对这类稿件优先使用文件转换，并保留原稿。此次证据不足以给所有宿主设定统一容量上限，也未覆盖真实超时、最低 macOS 或正式签名包。#22 继续开放。

### 2026-12-01 候选版服务处理方法对照

使用候选源码 `acaef92` 的 Release 检查程序，从仓库生成器重新生成上表的 10 MiB 短段落 CRLF 语料。输入 SHA-256 为 `8a020df3f5bf1f4e69a4b080da6616d69448a39a30e01a35b3683a8518edb816`，与两宿主原试验相同。把全文写入独立 NSPasteboard，直接调用从 App 源码编译的 `TextConversionService.convertSelectedText`，以默认 s2t 转换。读回的 UTF-8 与 OpenCC 1.4.2 CLI 的 10,485,760 字节期望文件逐字节相同，SHA-256 为 `b00171e98ff0187530a7b44caeed0ec4532b991a5604fd6bbe2ce6d82c7f91bc`。该检查只替换了通知窗口的后续动作。

对同一期望文件移除 CRLF 前的 98,922 个空格并补上末尾 CRLF 后，哈希与两次 Xcode 实存记录均吻合。因此，对完整原始输入直接调用候选版提供者时，转换保留了这些空格。Xcode 菜单调用时送入和取回的服务剪贴板没有同步采样，仍需对照宿主送出的选文、服务返回的文本和 Xcode 替换及整理后的编辑器内容。本轮未重测菜单耗时或触发系统超时。

### 复核资料

11 月 28 日没有采集 Xcode 的「自动移除行尾空白」设置。12 月 1 日只读查询 Xcode 偏好域也未发现对应显式值，无法据此还原测试时的有效设置。该选项对编辑后文本的整理是待排除因素。关于 Xcode 的结论仅限于这些隔离文稿的实存结果；未对其他用户设置和宿主做外推。

含行尾空格的 LF 对照取第 1 步生成的短段落输入，按下式构造。已重新生成并核对输入与 s2t 期望文件的 SHA-256，与 samples.json 最后一行完全一致。

```python
n = 10485760
lf = source_bytes.replace(b"\r\n", b"\n")
prefix = (lf + lf)[:n-5].decode("utf-8", errors="ignore").encode("utf-8")
fixture = prefix + b" " * (n - 1 - len(prefix)) + b"\n"
```

候选检查程序、SwiftPM 清单及独立偏好域测试驱动保存在本机证据目录 `~/Library/Application Support/Codex/ui-evidence/OpenCCman/v2.4-candidate/acaef92/issue305-entry-matrix/`。以 `swift build --package-path probe --build-system native -c release` 构建。准备含 input.txt、expected.txt 的独立 CASE 目录后，设置 QA_SUITE 为新测试域，运行 `probe/.build/release/CoreChecks "$CASE" s2t`。Provider.swift 直接取自 AppDelegate.swift 的服务处理类，AppDelegate.postWindowNotification 由空方法替代；读取传入的独立 NSPasteboard、转换、写回及读回字节比较均真实执行。经 git diff 核对，从 309bfb67 到 acaef92 的 AppDelegate.swift 没有改动。

`.build/release/CoreChecks` SHA-256 为 `7a982c9c77d398ca9fcd6818976db2efb2b305e8dd9ce5899775df006ec70001`。

`Sources/CoreChecks/Provider.swift` SHA-256 为 `163929ef85eb1e20848a4797ee114a5e32e8e3c9d460d20a2b42c2669f089c65`。

`Sources/CoreChecks/PresetProbe.swift` SHA-256 为 `049e701c255528dee706d84376c4f04e00b5424898b02a0af5b483ac6dc8622a`。

### 2026-12-01 同一剪贴板文本在两个宿主中的替换对照

在 Xcode 27.2（27B52）和 TextEdit 的独立纯文本文稿中全选原文，粘贴相同的繁体文本，读取保存前的编辑器内容，再保存并比较文件。全程未调用系统服务。下列 Python 表达式可重建粘贴的 63 个 UTF-8 字节，每行末尾有两个 ASCII 空格。

```python
paste = "".join(line + "  \r\n" for line in ["簡體中文 軟件", "第二行 鼠標", "第三行 臺灣"]).encode()
```

| 宿主 | 保存前观察 | 实存结果 | 实存 SHA-256 |
| --- | --- | --- | --- |
| TextEdit | 编辑器文本与粘贴内容一致 | 63 字节，与粘贴内容逐字节相同 | `0d832746f81a5bc90308a9999ff978b0c0d3e8ba863da8f2e59f5c28fe6d1e5a` |
| Xcode | 编辑器前两行已没有行尾空格 | 57 字节，恰好去掉六个行尾空格，三个 CRLF 均保留 | `081fa033f75def465df15e5e5734e50161a6704255470a53877b9f9fc861f4c0` |

普通粘贴即可在本机 Xcode 复现行尾空格丢失。此小样本没有采集原 10 MiB 服务调用的剪贴板往返，原试验中空格消失的确切阶段仍待确认。原始粘贴字节、两份实存文件及观察记录保存在本机证据目录 `~/Library/Application Support/Codex/ui-evidence/OpenCCman/22-hosts-20261128/xcode-replacement-9kfqfvg7/`。

### 2026-12-01 服务提供者无响应时的系统行为

在 macOS 27.2.1（26B131）用独立 AppKit 调用程序执行 `NSPerformService`。服务提供者使用本机既有 arm64 Debug QA 产物，重新指定 Bundle ID、端口和服务菜单名，按项目沙盒权限 ad-hoc 签名并核对系统注册。注册名为 `OCM22 Timeout Probe Convert`，业务代码所在 `OpenCCman.debug.dylib` 的 SHA-256 为 `eaefd30234595ac79f374dc7c2ccc068b635efc3f1ee84e1c037effb818e6d1d`。复用产物的精确源码提交未独立确认。

每次将同一份 10 MiB 文本写入唯一的服务剪贴板，三次调用同一服务。语料重复「鼠标里面的硅二极管坏了，导致光标分辨率降低。」加 CRLF，剩余字节用 ASCII 小写 x 补齐。调用程序基于仓库 `Tests/Benchmarks/ServicesWaitProbe.swift`，额外在自己的 AppKit 模态循环中记录系统提示并结束弹窗。计时截止于服务返回；独立读取全文、计算哈希和比较不计入耗时。

| 提供者状态 | 调用耗时 | 系统返回与完整剪贴板 |
| --- | --- | --- |
| 正常运行 | 0.961 秒 | 成功，逐字节匹配独立 OpenCC s2t 输出 |
| 定向发送 SIGSTOP 并确认进程已暂停 | 30.221 秒 | 失败，10,485,760 字节仍与原始输入相同 |
| 向同一进程发送 SIGCONT 后重新调用 | 0.759 秒 | 成功，逐字节匹配同一期望输出 |

暂停期间，调用方在 30.208 秒读到系统提示，说明提供者没有响应并建议重新打开 App；标准错误同时报告未及时返回剪贴板数据。该单次故障注入验证了系统超时返回、失败返回时的原稿及恢复后的新请求。自然负载触发超时的文稿大小、TextEdit／Xcode 的超时交互及文件落盘另待验收，容量决定沿用前文。各次调用的元数据、系统提示和完整哈希见[实测记录](timeout-samples.json)。本机测试驱动与原始日志在 `~/Library/Application Support/Codex/ui-evidence/OpenCCman/22-hosts-20261128/timeout-control-WhGpUw/repeat/`。验收后已退出隔离进程并撤销该服务的注册。

### TextEdit 菜单超时与原稿恢复

在上述 12 月 1 日的同机环境，用独立 TextEdit 进程打开同一份 10 MiB 测试文件；每次操作核对进程 PID 和文稿的文件 URL。先退出无关 OpenCCman QA 实例，只启动并注册上述隔离服务提供者。核对全文选区为 3,700,872 个 UTF-16 单元，暂停提供者，从 TextEdit 的「服务」菜单选择专用转换项。

- TextEdit 显示系统弹窗，说明服务提供者没有响应，可重新打开应用。确认弹窗后，直接读取编辑器全文，并在发出保存操作后读取磁盘文件，两者均与原始 10,485,760 字节相同。此处没有单独测量弹窗出现时间。
- 恢复提供者，在同一文稿重新执行相同菜单项。完整编辑器内容与独立 OpenCC s2t 输出逐字节相同。首次发出保存操作后，磁盘上仍是原稿；采样显示 TextEdit 主线程正在跟踪菜单。收起菜单并关闭该测试文稿后，再读磁盘文件，完整内容与独立输出相同，SHA-256 为 `826492f1a43b5be6738de99a8d6bb4c2863ce1f28651c68c62b3293c68d58d86`。以这次落盘读回为准。
- 本机记录位于 `~/Library/Application Support/Codex/ui-evidence/OpenCCman/22-hosts-20261128/timeout-control-WhGpUw/textedit-KUVSOh/`，含运行日志、编辑器读回、最终文件及 result.json。结束时已退出隔离提供者并撤销其服务注册。这次点验覆盖 TextEdit。后续的 [Xcode 超时、恢复和保存实测](late-reply.md#xcode-独立文稿)使用 LF 合成稿。

### 超时返回后，服务还能否写回

12 月 2 日在 AppKit 调用程序中保留失败请求的专用剪贴板。超时返回时仍读到原文，恢复提供者后又从同一个剪贴板读到了完整转换结果。延后重试时也观察到了这一现象。同机另用 Xcode 的真实菜单采样，在前述观察时段内编辑器和磁盘都保留原稿。主动重试后实存文件与预期逐字节相同。[采样与复验步骤](late-reply.md)
