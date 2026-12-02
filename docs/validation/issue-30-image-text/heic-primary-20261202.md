# HEIC 主图与所选图片一致（#30）

2026-12-02，基线 `bbe58ea901b3dc803835111ca9d9244b059f0514` 加本轮主图索引修复。此前[历史记录](workspace.md#iphone-文件选择器导入-heic2026-12-01)中的系统缩略图为 SECOND PAGE、校对却为 FIRST PAGE，是旧实现的真实行为，保留不改。本轮经维护者确认，OCR 应读取所选 HEIF 的主图，仍只识别一张图片。

## 实现与 API

`ImageTextRecognizer` 将固定索引 0 改为 `CGImageSourceGetPrimaryImageIndex(source)`，其余缩略图尺寸、方向处理、语言及取消逻辑保持原样。按 [Apple API 文档](https://developer.apple.com/documentation/imageio/cgimagesourcegetprimaryimageindex%28_%3A%29)和 Xcode 27.2 SDK 的 `CGImageSource.h`，此 API 从 macOS 10.14／iOS 12 可用，非 HEIF 格式返回 0，已低于项目的 macOS 12／iOS 15 最低版本。直接使用平台语义，没有新增索引回退策略或第三方依赖。

构建及运行的生产识别器 SHA-256：`16dae2100d05f2325474be427f69006a4b5cbc19327a9d58ae17f6760846b935`。两端构建发生在首次提交之前；`mac-build-identity.json`／`ios-build-identity.json` 分别记录基线、当时产品 diff、此源码哈希及实际二进制哈希，不以基线 SHA 冒充已修复产物。

## 定向回归与旧实现对照

`bash scripts/check-image-text.sh` 通过。新增样本在测试中用系统 CoreText 绘制 FIRST PAGE／SECOND PAGE，再由 ImageIO 直接编码双图 HEIC，分别指定主索引 0 和 1。先断言图像数及主索引，再核对生产 OCR 全文恰为被选主图的单句，避免把两张文字合并后也算通过。无需安装编码器、下载图片或增加编译／安装依赖。

| 条件 | 实际结果 |
| --- | --- |
| 双图 HEIC，主索引 0／1 | 分别只有 FIRST PAGE／SECOND PAGE |
| 单张 PNG、JPEG、HEIC，编码时未显式设置主图属性 | ImageIO 返回索引 0，全文均为 SINGLE PAGE |
| 原有公开 PNG、镜像像素＋方向 2 的 HEIC | 中文识别断言及方向元数据通过 |
| 空白图、损坏数据、立即取消 | 分别拒绝无文字、不可读数据及取消结果 |
| 已有活动请求取消探针 | 用本轮生产识别器重跑，不取消正对照与三轮取消／新图识别均通过，报告在 `active-cancel/report.json` |

另将基线 `bbe58ea` 的旧生产识别器与**本轮同一份回归**一起编译。旧代码通过主索引 0，随后在主索引 1 退出 1，明确输出：

```text
FAIL: OCR did not select HEIC primary image at index 1: FIRST PAGE
```

这项负对照见 `baseline-result.json`／`baseline-check.log`；不是用编译失败或其他断言失败替代。初次优化断言没有留下可识别日志的试跑未计作该对照；最终回归为主图文字不符输出明确诊断后退出 1。

已知旧合成样本也经生产服务复核：SHA-256 `e5be8c83…12b2` 的主索引 0 文件返回 FIRST PAGE；SHA-256 `3f2103a1…3982` 的主索引 1 文件返回 SECOND PAGE，均与独立主图识别一致。

## 两端构建与 iPhone 原生路径

Xcode 27.2（27B52），`/Applications/Xcode.app`，独立 DerivedData，按 CI 参数先后构建 Debug：macOS `ARCHS="arm64 x86_64"` 与 iOS Simulator `ARCHS=arm64`（含分享扩展），均成功；`CODE_SIGNING_ALLOWED=NO`，锁定依赖文件未变。两次构建使用 `-jobs 2` 和低优先级，未操作其他任务的测试进程。

原生点验使用新建专用 iPhone 17 模拟器、iOS 27.0（24A434）、英文默认字号，UDID `28AA700C-3A21-4661-8787-480505DC1393`。安装实际构建的 Debug 2.4（30），隔离标识 `org.gewill.OpenCCman.HEICPrimaryQA`；仅向该测试进程传 `-isPro YES -lastPresentedWhatsNewVersion 2.4`。使用 AXe 2.1.1 agent 按 UDID 操作；Files 远程控件没有完整进入 App 节点树时，以当前截图定位可见文件。首次转换出现的系统评分弹窗选择 Not Now，未评分。

| 原生步骤 | 页面与业务结果 |
| --- | --- |
| 内置例句 → Convert | 原文为「鼠标里面的硅二极管坏了，导致光标分辨率降低。」；结果为「鼠標裏面的硅二極管壞了，導致光標分辨率降低。」 |
| Text from Image → Choose Image → Browse → On My iPhone → HEIC Primary QA | 两个旧合成文件的缩略图文字可清楚读到 FIRST PAGE／SECOND PAGE |
| 选 primary-1.heic，核对后 Cancel | 校对全文 SECOND PAGE；取消后上述中文原文和结果均完整保持 |
| 重开并选 primary-0.heic，核对后 Cancel | 校对全文 FIRST PAGE；取消后中文原文和结果仍完整保持 |
| 再选 primary-1.heic → Use as Source → Convert | 应用后原文 SECOND PAGE、结果为空；转换后结果恰为 SECOND PAGE |

所用图片只复制到本轮新模拟器的本地文件提供方专用目录，没有读取个人图片或 iCloud。结束后 QA 已终止，模拟器已定向关闭并重读为 Shutdown；任务开始前已 Booted 的其他设备未操作。Mac 开发签名 QA 包 `HEICPrimaryQA.app` 已备齐并验证嵌套签名，本轮没有启动其原生文件选择界面。

## 本地证据与边界

证据目录：`~/Library/Application Support/Codex/ui-evidence/OpenCCman/30-heic-primary-20261202/`。包含正负回归日志、已知样本服务报告、两端构建日志／身份、`ui-result.json`、各步骤 AXe 原始结果及模拟器前后状态。精选三张截图为 `ui-files-ready.png`（选择器缩略图）、`ui-primary-1-reviewed.png`（全文校对）、`ui-final-workspace.png`（原文与转换结果）；哈希索引见 `evidence-index.json`。媒体保留本机，未上传 GitHub。

未运行全量测试或新增 UI 测试套件。本轮不代表最低系统、实体设备、分发签名包或 Mac 原生选择器验收，不关闭 #30，不发布。
