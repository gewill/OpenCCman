# 服务超时返回后的迟到回写

2026-12-02，在 Apple M4 Pro、macOS 27.2.1（26B131）、Xcode 27.2（27B52）上，用 AppKit 程序调用系统服务。系统已提示提供者没有响应，`NSPerformService` 已返回失败。此时保留调用方的专用剪贴板，再恢复提供者，仍能从同一个剪贴板读到转换后的全文。

## 取样条件

复用 [12 月 1 日的隔离提供者](README.md#2026-12-01-服务提供者无响应时的系统行为)，服务名为 `OCM22 Timeout Probe Convert`。本轮核对了 ad-hoc 签名、Bundle ID `org.gewill.OpenCCman.Timeout22Probe` 和业务动态库 SHA-256 `eaefd30234595ac79f374dc7c2ccc068b635efc3f1ee84e1c037effb818e6d1d`。这份 Debug 产物的精确构建提交未独立确认。

输入沿用[两宿主正常转换时的 LF 样本](README.md)，末尾有换行，行尾无空格。输入和 OpenCC 1.4.2 CLI 的 `s2t` 预期结果都是 10,485,760 字节；SHA-256 分别为 `1260aa2326c0e69754fc3ba2aa0c3af4fd99d429eee76d2d56166b839167f5f3`、`5d75aabb58d30e96ea885e3f7296ad19909d1af2a649f134184384dd6ee830d8`。每轮均先等隔离提供者启动完成，实际调用一次系统服务并核对全文，再暂停该提供者进程。

| 恢复提供者后的操作 | 首次调用超时返回 | 仍暂停时 | 恢复后约 1 秒 | 恢复后约 3 秒和 10 秒 |
| --- | ---: | --- | --- | --- |
| 用另一个专用剪贴板立即重试 | 30.204 秒 | 完整原文 | 此次读取没有取得文本 | 完整预期结果 |
| 保留旧剪贴板，采样结束后才重试 | 30.190 秒 | 完整原文 | 完整预期结果 | 完整预期结果 |

随后用仓库中的探针重跑延后重试组，首次调用在 30.230 秒后返回失败。恢复后约 0.2 秒读到原文，约 1、3、10 秒均读到完整预期结果。

三轮均收到指明该服务的系统超时提示。恢复后首次及约 0.2 秒的采样均读到原文。旧剪贴板的 `changeCount` 从 1 变为 2。表中“没有取得文本”表示当次 `string(forType: .string)` 返回 nil。采样只能界定观察时点。三个新请求分别使用各自的专用剪贴板，都得到了逐字节匹配的结果。

## 复验

1. 按上面的 LF 规则生成输入，使用 `opencc --include-tofu-risk-dictionaries -c s2t -i INPUT -o EXPECTED` 生成对照。准备英文环境下已注册、启动完成的独立 QA 服务，并先用[普通调用探针](../../../../Tests/Benchmarks/ServicesWaitProbe.swift)确认正常结果。调用只使用专用剪贴板。
2. 用 `xcrun swiftc Tests/Benchmarks/ServicesLateReplyProbe.swift -o "$probe"` 编译[延迟采样探针](../../../../Tests/Benchmarks/ServicesLateReplyProbe.swift)。每轮新建空目录 `trial`；用 `SIGSTOP` 暂停本轮启动的隔离提供者，并确认其进程已暂停。
3. 运行 `"$probe" "OCM22 Timeout Probe Convert" "$input" "$expected" "$trial"`。探针在本进程确认英文系统超时弹窗，等同步调用返回后读取整个专用剪贴板，完成本次读回后才写出 `$trial/timeout-observed`。看到标记后，对同一提供者发送 `SIGCONT`，随即创建空文件 `$trial/provider-resumed`。
4. 探针在读到恢复标记后定时采样，输出每次读取的长度、哈希、与原文和期望全文的比较结果。它只在准备请求时写入一次剪贴板。用第二个普通探针进程做重试，可分别安排在恢复后立即运行、或等采样进程退出后运行。结束后退出隔离提供者并撤销其服务注册。

本轮针对 AppKit 调用方保留的请求剪贴板。TextEdit 与 Xcode 的编辑器是否在服务恢复后自动替换、保存后的磁盘内容以及自然负载造成的超时，须由相应宿主实测。通用剪贴板未参与。原始日志与驱动保存在本机 `~/Library/Application Support/Codex/ui-evidence/OpenCCman/22-xcode-timeout-20261202-ddIX9m/`。
