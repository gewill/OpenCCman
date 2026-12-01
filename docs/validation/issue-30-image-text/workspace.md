# 工作区图片取字验收

2026-12-01，源码基线 `4aa99e6` 加本次工作区改动，Xcode 27.2，Debug 2.4 (30)，隔离包 `org.gewill.OpenCCman.OCR30QA`。从系统文件选择器导入 PNG、JPEG 或 HEIC 的第一张图像。按 EXIF 方向解码，识别图像长边最多 3072 像素。这个上限约束提供给 Vision 的图像尺寸；实际内存峰值还取决于系统解码器和识别模型。App 只访问用户选取的文件，使用系统 Vision 执行识别。测试期间仅使用项目公开样本。

- macOS 27.2.1，英文，默认缩放。从系统打开面板选择已有简体商店截图，识别出的结果段落把「裏」读作「裹」。在校对框改成「鼠标里面的硅二极管。」后点击 Use as Source，工作区原文完全相同，结果为空。点击 Convert 得到「鼠標裏面的硅二極管。」。再次打开校对框、输入其他文字并取消，原文和已转换的结果均保留。
- iPhone 17 模拟器，iOS 27.0，402 × 874，英文。从 On My iPhone 选取同一张 PNG；识别的简体段落与测试稿吻合，繁体段落开头被读作「昆標裹面」。点击 Use as Source 后，工作区收到含该误识别的完整文本，结果框为空。手动转换后简体段落变为「鼠標裏面的硅二極管壞了，導致光標分辨率降低。」。切到 XXXL 后重新打开校对面板，检查按钮与提示可读，点 Cancel 返回。恢复原字号并关闭本次启动的模拟器。
- `bash scripts/check-image-text.sh` 实际调用 App 识别器，检查项目公开截图、空白 PNG、损坏数据与已取消任务。工程、本地化、控件尺寸和编辑器定向检查通过。macOS 双架构与 arm64 iOS Simulator 构建通过。
- JPEG、HEIC、最低系统、iPad、真机资源占用、签名包和 VoiceOver 体验尚未验收。本轮设备界面只验证 PNG。图片识别耗时与 OCR 用字取决于设备和系统模型。

### HEIC 方向与多图容器对照（macOS，2026-12-01）

直接调用与 `0ded112` 相同的 `ImageTextRecognizer.recognize`，分开核对文字朝向和多图文件的取图范围。

- **方向。** 将同一张公开简体工作区截图制成八份 HEIC，分别设置方向值 1 至 8，并反向变换底层像素以保持显示方向一致。用 ImageIO 读回文件方向，再运行识别器。八份结果均包含完整的「鼠标里面的硅二极管坏了，导致光标分辨率降低。」。断言仅覆盖该句，其余识别文本没有逐字校验。
- **多图。** 用两张 900 × 320 的白底黑字 PNG 分别标记 FIRST PAGE、SECOND PAGE。用 libheif 1.23.7 的 `heif-enc -o forward.heic FIRST.png SECOND.png` 打包，交换入参再生成 reversed.heic。两次 ImageIO 都读到两张图像；将文件 URL 交给识别器，第一次全文恰为 FIRST PAGE，交换后恰为 SECOND PAGE。两个顺序下均只返回第一张图像的文字。
- 本机证据位于 `~/Library/Application Support/Codex/ui-evidence/OpenCCman/30-ocr-20261201/`。方向样本与元数据在 `orientations/`，双图样本、检查程序和实际输出在 `multi-heic-ccAtcm/`。本次覆盖 Mac 识别器，HEIC 的系统选取、校对界面和真机行为仍待验收。

### iPhone 文件选择器导入 HEIC（2026-12-01）

iPhone 17 模拟器，iOS 27.0，英语，上述隔离包，已安装可执行文件 SHA-256 为 `f10e3fa1f9e57ece8e4af9147b77282a02bdc99ba8c8fb5bf7d05b0a1391a451`。在「Text from Image → Choose Image → On My iPhone」依次选取两份 HEIC。

1. 选取方向值为 6 的公开工作区截图。校对框出现完整简体样例句，同时将图中繁体段落开头识别成「昆標裹面」。点 Use as Source 后结果为空，再点 Convert。用独立 OpenCC 的 s2t 转换从工作区读回的完整原文，与工作区结果逐字节相同（各 292 个 UTF-8 字节）。这项比较验证识别后文本的转换，OCR 错字仍需校对。
2. 选取双图样本 `second-primary.heic`（SHA-256 为 `3f2103a182110dc6ea395ec32dd501ef17f48d1dc8fe035f7d165bf6ca223982`）。它由上节的 forward.heic 仅将 `pitm` 主图 item ID 从 1 改为 2 得到。ImageIO 读回两张图像，主图索引为 1；分别识别索引 0 和 1，文字依次为 FIRST PAGE 和 SECOND PAGE。系统文件选择器缩略图显示 SECOND PAGE，校对框只显示 FIRST PAGE。点 Cancel 后读回工作区，原文与上次转换结果均完整保留。
3. 定向回归 `bash scripts/check-image-text.sh` 用仓库公开截图生成底层像素水平镜像、方向标记为 2 的 HEIC，核对写入的方向值并检查识别结果。当前实现通过；在独立源码副本关闭 ImageIO 缩略图方向变换，镜像稿的中文断言失败。

在测试源码提交 `3005313` 上重跑该脚本，退出码为 0，依次输出：

```text
PASS: recognized mirrored HEIC with its orientation tag
PASS: recognized screenshot text, rejected blank and corrupt images, discarded cancelled work
```

系统选择器、正反对照日志和独立 OpenCC 输出的本机记录在 `~/Library/Application Support/Codex/ui-evidence/OpenCCman/30-ocr-20261201/iphone-heic-xyAnRO/`。测试后已移除复制进模拟器的两份样本并关闭模拟器。实体 iPhone、最低系统、签名包的 HEIC 流程仍待验收。
