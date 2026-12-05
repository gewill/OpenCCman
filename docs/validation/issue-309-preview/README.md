# 多配置预览的输入上限

2026-12-01，在 Apple M4 Pro、macOS 27.2.1、Xcode 27.2 上，使用应用基线 `7fb3a3c` 的 ChineseConversionService 与锁定的 SwiftyOpenCC `f5ba852` 编译 Release 命令行探针。取 wrapper 回归样本中不同输入，依原顺序用 LF 拼接，重复并截取指定数量的 Unicode 码位。每种长度单独启动一个进程，串行转换全部 16 个配置并保留全部结果；计时不含写盘。每个进程记录首轮耗时和随后三轮的中位数。这里的冷启动指进程内首次建立转换器，文件系统缓存未清除。

| Unicode 码位 | UTF-8 字节 | 首轮（毫秒） | 缓存后三轮中位数（毫秒） | 进程峰值 RSS（MiB） |
| ---: | ---: | ---: | ---: | ---: |
| 256 | 712 | 78.47 | 0.16 | 62.3 |
| 1,024 | 2,832 | 70.50 | 0.79 | 60.7 |
| 4,096 | 11,285 | 74.35 | 2.73 | 59.2 |
| 16,384 | 44,028 | 85.27 | 12.04 | 62.9 |

四种输入分别用 OpenCC 1.4.2 CLI 单配置转换，64 组 UTF-8 输出逐字节相同。对照命令使用 `opencc --include-tofu-risk-dictionaries -c <配置>.json -i input.txt`，与 wrapper 加载生僻字词典的策略一致。省略该选项时，最长样本中有五个繁转简配置在「殢」等字上出现差异。

本地实现以 16 KiB UTF-8 为预览上限，让常见的四千字中文片段落在上限内，同时限制 16 份结果的输入规模。选区和整篇文本使用同一上限，超出即提示，可重新选取较短片段。该数值是首版实现选择；上表未测 SwiftUI 文本布局、iOS 设备内存或 App 的主线程帧时间。

定向回归随 `python3 scripts/check-core.py` 运行，验证正好 16 KiB、超出一字节、大文稿的短选区、只有光标以及取消场景。比较预览结果与工作区单配置转换的 UTF-8 字节。

## Mac 工作区点验

使用上述基线加本任务工作区改动构建的 Debug 隔离包，英文、默认字号。在「前段：鼠标里面的软件。末段。」中只选取「鼠标里面的软件」，台湾词组预览显示「滑鼠裡面的軟體」。点击选用后，原文及选区均保留，结果框仍为空。再点工作区转换，结果为「前段：滑鼠裡面的軟體。末段。」。该历史轮次测的是独立 QA 编译入口，当时尚未确认正式权益策略。其后[产品决定](../../OPENCC_ROADMAP.md)明确所有用户免费预览、预览及选用不计次；[2026-12-02 耗尽次数后的 Mac GUI 验收](exhausted-quota-20261202.md)另行核对生产路径。

在同一隔离包切换到 150% 后，用整篇测试稿打开预览，读到台湾词组配置的完整结果和选用按钮。点击 Done 返回后，在设置中恢复并确认 100%。

## iPhone 模拟器点验

iPhone 17 模拟器（iOS 27.0），英文，默认字号。使用内置示例，预览的台湾标准配置显示「鼠標裡面的硅二極管壞了，導致光標分辨率降低。」。选用该行后摘要切换至台湾标准，原文完整，结果框仍为空；点击转换后整篇输出与该行一致。改用系统 XXXL 后重新打开预览，确认结果与选用按钮可读，点击 Done 返回仍保留台湾标准。已恢复原字号并关闭本次启动的模拟器。当时未覆盖 iPad 窄窗。后续窄窗记录见下文，真机及 VoiceOver 体验仍待验证。

## iPad 原生选区点验

2026-12-01，iPad Pro 11 英寸（M4）模拟器、iPadOS 27.0，英文，竖屏全宽。Debug 隔离包基于 `7fb3a3c` 加本任务工作区改动，主程序 SHA-256 为 `a85f05926eea984be577bda800d4ee6755b0e633a3363410284c0a454a04bfea`。

1. 内置示例全文预览中，台湾标准行显示「鼠標裡面的硅二極管壞了，導致光標分辨率降低。」。选用后结果框仍为空。点击工作区转换后，结果与该行完全相同。
2. 聚焦原生原文编辑器，双击选中「鼠标」。确认出现两个选区手柄后打开预览，台湾标准行显示「鼠標」，台湾词组行显示「滑鼠」。选用台湾词组后，原文仍是完整示例，结果仍显示上一次转换的全文。
3. 再点工作区转换，结果变为「滑鼠裡面的矽二極體壞了，導致游標解析度降低。」。测试后关闭模拟器。

本机原始画面及控件记录位于 `~/Library/Application Support/Codex/ui-evidence/OpenCCman/309-preview-20261201/`，其中 `ipad-word-selected.png` 与 `ipad-word-idiom.png` 分别记录原生选区与片段预览，`ipad-idiom-final-verified.json` 记录最终正文。


## iPhone 超限文稿中的短选区

在提交 `9ad5652` 上，按 [CI 构建参数](../../CI.md) 构建 Debug 隔离包，额外传入 `'SWIFT_ACTIVE_COMPILATION_CONDITIONS=$(inherited) CONFIGURATION_PREVIEW_QA'` 及 `OPENCCMAN_BUNDLE_ID=org.gewill.OpenCCman.Preview309MobileQA`。iPhone 17 模拟器（iOS 27.0）通过文件选择器导入 16,385 字节的 UTF-8 文稿。预览全文时出现 16 KiB 上限提示，列表中没有配置行。返回同一稿件，在原生编辑器中用键盘选中开头的「鼠标」，重新预览后台湾标准行显示「鼠標」。原始控件记录见本机证据目录的 `limit-error.json` 和 `limit-range-ready.json`。

## iPad 窄窗选用底部配置

2026-12-02 复核前一天保存的 iPad 模拟器英文界面记录。原生控件树测到 OpenCCman 窗口为 **375 × 758 pt**。打开多配置预览后，向下滚动，窄窗截图可见最后一行「Japanese Shinjitai → Japanese Kyūjitai」及其选用按钮。控件记录中的该按钮对应 `jp2t`。选用后，工作区摘要由台湾词组变为日文新字体转旧字体，示例原文逐字保持一致，结果框仍为空。

这些记录来自同一 App 进程。窗口放大后的控件树记录为 786 × 1175 pt，选用瞬间的宽度没有独立采样。本机原件在上述证据目录的 `ipad-narrow-eovz3y/`，其中 `after-resize.json` 记录窄窗尺寸，`bottom.png` 显示底部按钮，`scrolled.json`、`applied.json` 和 `settled.json` 记录选用前后的配置和稿件。这组历史文件未记录可独立核实的安装包提交，本次没有在新构建上重做界面操作。

## 预览进行中取消

2026-12-02 在 macOS 27.2.1、Xcode 27.2（27B52）上，使用 `be387ff` 的生产转换服务、项目锁定的 SwiftyOpenCC `f5ba852` 与 Release 探针。每次用新进程预览 2,700 组「鼠标」（16,200 UTF-8 字节）。用 1、8、14 个存活转换器作为触发阈值，首次实际采到 1、8、14 个，重跑下方命令时采到 1、8、15 个。六次都在采到少于 16 个转换器后立即请求取消，旧任务均以 `CancellationError` 结束。随后在各自进程中预览「软件」，均按预期顺序得到 16 行，每行 UTF-8 字节与单独调用相同配置的结果一致。

用存活转换器数判断计算已经开始。它不能测出取消延迟或精确到中断了哪一个字。该探针覆盖服务层。另用 [Mac 工作区关闭预览后立即换稿的实测](mac-dismiss-20261202.md) 核对了弹层和新稿的显示。[iPhone 16 模拟器上的同场景实测](iphone-dismiss-20261202.md)还逐项核对了新稿的 16 项预览结果。

在仓库根目录执行以下命令可重跑。每个目标单独启动进程，错过采样窗口时该次检查会失败。

```bash
set -eu
probe_dir="$(mktemp -d)"
mkdir -p "$probe_dir/Sources/Probe"
cp OpenCCman/Services/ChineseConversionService.swift Tests/Diagnostics/ConfigurationPreviewCancellation.swift "$probe_dir/Sources/Probe/"
cat > "$probe_dir/Package.swift" <<'SWIFT'
// swift-tools-version: 5.9
import PackageDescription

let package = Package(
  name: "Probe",
  platforms: [.macOS(.v12)],
  dependencies: [
    .package(url: "https://github.com/gewill/SwiftyOpenCC", revision: "f5ba852583e1fce34889da71f21a644359abe398")
  ],
  targets: [.executableTarget(name: "Probe", dependencies: [.product(name: "OpenCC", package: "SwiftyOpenCC")])]
)
SWIFT
swift build -c release --package-path "$probe_dir"
bin_dir="$(swift build -c release --package-path "$probe_dir" --show-bin-path)"
for target in 1 8 14; do "$bin_dir/Probe" "$target"; done
```

[选区预览后编辑原文、转换与历史恢复的连续验收](edit-history-20261203.md)补齐同一隔离会话的交叉流程。
