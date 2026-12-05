# 工作区图片取字验收

2026-12-01，源码基线 `4aa99e6` 加本次工作区改动，Xcode 27.2，Debug 2.4 (30)，隔离包 `org.gewill.OpenCCman.OCR30QA`。从系统文件选择器导入 PNG、JPEG 或 HEIC 的第一张图像。按 EXIF 方向解码，识别图像长边最多 3072 像素。这个上限约束提供给 Vision 的图像尺寸；实际内存峰值还取决于系统解码器和识别模型。App 只访问用户选取的文件，使用系统 Vision 执行识别。测试期间仅使用项目公开样本。

- macOS 27.2.1，英文，默认缩放。从系统打开面板选择已有简体商店截图，识别出的结果段落把「裏」读作「裹」。在校对框改成「鼠标里面的硅二极管。」后点击 Use as Source，工作区原文完全相同，结果为空。点击 Convert 得到「鼠標裏面的硅二極管。」。再次打开校对框、输入其他文字并取消，原文和已转换的结果均保留。
- iPhone 17 模拟器，iOS 27.0，402 × 874，英文。从 On My iPhone 选取同一张 PNG；识别的简体段落与测试稿吻合，繁体段落开头被读作「昆標裹面」。点击 Use as Source 后，工作区收到含该误识别的完整文本，结果框为空。手动转换后简体段落变为「鼠標裏面的硅二極管壞了，導致光標分辨率降低。」。切到 XXXL 后重新打开校对面板，检查按钮与提示可读，点 Cancel 返回。恢复原字号并关闭本次启动的模拟器。
- `bash scripts/check-image-text.sh` 实际调用 App 识别器，检查项目公开截图、空白 PNG、损坏数据与已取消任务。工程、本地化、控件尺寸和编辑器定向检查通过。macOS 双架构与 arm64 iOS Simulator 构建通过。
- 这一轮设备界面只验证了 PNG。后续 HEIC 和 iPad JPEG 点验见下文。最低系统、真机资源占用、签名包和 VoiceOver 体验仍待验收。图片识别耗时与 OCR 用字取决于设备和系统模型。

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

### iPad 的 JPEG 导入、校对与转换（2026-12-01）

使用 Xcode 27.2（27B52），从 `59ed0da` 构建 Debug 2.4（30），安装到新建的 iPad Pro 11 英寸（M4）模拟器，iPadOS 18.6（22G86），英文界面。隔离包标识为 `org.gewill.OpenCCman.OCR30iPadQA`。以下命令使用项目已公开的简体工作区截图生成输入：

```sh
sips -s format jpeg -s formatOptions 85 docs/release/store-assets-2.0-20260926/ios/zh-Hans/01-workspace.png --out "$TMPDIR/OpenCCman30-iPad.jpg"
```

1. 在工作区点 Text from Image → Choose Image，在系统选择器的 On My iPad 选取该 JPEG（1320 × 2868，SHA-256 为 `2a4b731aec672d00653dc86cd0a202f9d7836a24afb84cc2455f1568ed26efa6`）。校对框里，简体样例的「分辨率」被识别为「分辦率」；繁体样例句与原图逐字一致。
2. 在校对框用屏幕键盘把「蛋 转换设置」改为「转换设置」，保留其他识别文本。点 Use as Source，工作区原文与校对后的完整文本逐字节相同，此时结果框为空。
3. 点工作区 Convert，以独立 OpenCC 1.4.2 的 `s2t` 转换同一份校对后的原文。读回的完整结果与对照均为 304 个 UTF-8 字节，SHA-256 为 `bff725e675bb7c20daf223283c2acb8bfeccb05ce5ef4814299fd180d230b33c`。「分辦率」保留在输出中，能追溯到转换前的识别文本。

本机证据位于 `~/Library/Application Support/Codex/ui-evidence/OpenCCman/30-ipad-jpeg-20261201/`，包括选择器画面和校对前后、工作区原文及结果的完整读数。此样例覆盖模拟器上的 JPEG 文件入口。实体 iPad 的识别质量和资源占用、最低系统与分发签名包仍待验收。

### 更换图片失败后保留校对稿（macOS，2026-12-02）

macOS 27.2.1（26B131），Xcode 27.2（27B52），英文 Mac 工作区。旧隔离包为 `org.gewill.OpenCCman.TallOCRValidation`。修复包为 `org.gewill.OpenCCman.ReviewRetryQA`，Debug 构建，源码基线 `2073f42` 加本次校对页改动。

1. 在校对框输入 `校对稿 QA30 👩🏽‍💻 é`，末尾是小写 e 和 U+0301。用系统文件选择器打开扩展名为 PNG、内容为 32 字节纯文本的文件。旧包显示读取错误，校对框变空，“Use as Source”禁用。修复包显示相同错误，校对稿完整，按钮可用。
2. 在修复包的同一校对页继续选择一张 300 × 200 的纯白 PNG。识别后显示“No text found”。点击“Use as Source”，工作区原文与输入的字符串按代码单元比较相同，结果框仍为空。
3. 再次打开校对页并输入同一份稿件，选择项目公开的简体工作区截图。新识别文本包含「鼠标里面的硅二极管坏了，导致光标分辨率降低。」，旧校对稿已被替换；此时点击 Cancel，工作区仍保留第 2 步的手稿。

本机样本和构建日志位于 `~/Library/Application Support/Codex/ui-evidence/OpenCCman/30-review-retry-20261202/`。另行运行 `bash scripts/check-image-text.sh` 验证识别器，按 CI 参数构建 macOS 双架构和 arm64 iOS Simulator（含分享扩展），均通过。本轮换图失败后的页面交互仅在 Mac 隔离包实测。

### iPhone 换图时保留手动输入的拼写（2026-12-02）

在同一台 iPhone 16 模拟器（iOS 18.6，393 × 852 点）、英文系统键盘上，先运行 #412 的隔离 Debug 2.4（30），再覆盖安装以 `533ed19` 为基线、仅在 iOS 校对框关闭自动纠错的构建。两次使用 Xcode 27.2（27B52）和同一隔离标识 `org.gewill.OpenCCman.ReviewRetryQA`。从系统文件选择器选取上节相同的损坏 PNG 和空白 PNG。

1. 在新的图片校对框用屏幕键盘输入 `A`，选取损坏图。两个构建均显示读取失败，原有的 `A` 可继续编辑。
2. 在 `A` 后点小写 b，确认校对框为 `Ab`。保持键盘显示，直接点 Choose Image，再选择空白图，等候“No text found”后点 Use as Source。下表为各步骤的控件读数。对照包在文件选择器出现时、第二张图开始识别前，就已经改写了手稿。

| 构建 | 输入后 | 打开选择器时 | 空白图报错后 | 工作区收到的原文 |
| --- | --- | --- | --- | --- |
| #412 对照包 | Ab | An | An | An |
| 关闭校对框自动纠错后 | Ab | Ab | Ab | Ab |

3. 在修复包中重新打开校对页，先选损坏图，再选项目公开的简体工作区截图。错误提示消失，新识别文本包含「鼠标里面的硅二极管坏了，导致光标分辦率降低。」。点 Cancel 后，工作区原文仍为 `Ab`，结果框为空。

本机原始控件读数、画面、两次安装的二进制哈希与构建日志位于 `~/Library/Application Support/Codex/ui-evidence/OpenCCman/30-iphone-retry-20261202/`。已移除三个测试样本并关闭模拟器。本次覆盖英文系统键盘的上述拼写；中文输入法组字、第三方键盘、iPad 实际交互、实体设备和分发签名包仍未在本轮验证。

[识别执行后取消与重开的分层证据](active-cancel.md)补充服务活动栈、取消结果、原生忙碌界面取消及其精确时序边界。

[2026-12-02 HEIC 主图一致性修复](heic-primary-20261202.md)保留上文旧实现记录，补充平台 API、旧代码失败对照及修复后的 iPhone 选择器／校对／取消保稿实测。
