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
