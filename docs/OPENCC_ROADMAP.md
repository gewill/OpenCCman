# OpenCC 支持与后续功能路线图

## [v2.4 版本排期](https://github.com/gewill/OpenCCman/milestone/4)

以下 13 项曾列入 v2.4 排期。按 2026-12-05 的发布决定，本次按已实现功能提审；#307 候选字改选与 #308 快捷指令扩展保留跟踪，后续交付。本轮验收的源码基线为 `develop` 上的 `7a70f8c`。2026-12-04，Mac 与 iPhone 16 Pro 均已通过 TestFlight 从 2.4（66，`acaef92`）覆盖升级到 2.4（67，`7a70f8c`），核对旧预设并实测日文字形、多配置预览、本地历史和图片取字。Mac 大文件恢复提示和服务菜单的长稿帮助仍待候选包复验。发版日期另定。

### 来源与目标转换

- [#305](https://github.com/gewill/OpenCCman/issues/305) **已合入。** 简体、OpenCC 繁体、台湾与香港之间可选 14 个官方配置。iPhone 17 Pro Max 和 Mac 已用 TestFlight 从 2.3（65）覆盖升级到 2.4（66），各核对了一组旧配置及其转换输出。实体 iPad 外接键盘操作与 VoiceOver 体验仍待实测。[iPhone 升级记录](https://github.com/gewill/OpenCCman/issues/305#issuecomment-7239879319) · [Mac 升级记录](https://github.com/gewill/OpenCCman/issues/305#issuecomment-7240040015) · [入口对照范围](https://github.com/gewill/OpenCCman/issues/305#issuecomment-7240403372) 本轮 Mac 先回装 66 建立基线，再升级到 67，两次均显示 OpenCC 标准繁体。iPhone 16 Pro 从原有 66 升级后保留台湾字形及台湾用词。两端各自的测试稿输出在升级前后一致。67 的四入口完整矩阵仍待验。 [候选包验收记录](https://github.com/gewill/OpenCCman/issues/305#issuecomment-7411765671)

### 系统入口与文件可靠性

- [#308](https://github.com/gewill/OpenCCman/issues/308) **等待前置验收。** Mac TestFlight 2.4（66）已运行 Shortcuts 的四个预设，短稿输出与锁定引擎逐字节一致，主页次数保持不变。[签名包实测](validation/issue-26-shortcuts/mac-signed-presets-20261203.md) 待 #26 关闭且 #305 的配置稳定后再扩展选择，并更新服务菜单与帮助说明。升级后须用原先保存的捷径直接运行，并与工作区相同配置的输出逐字节比较。[现有动作与系统验收](validation/issue-26-shortcuts/README.md)
- [#22](https://github.com/gewill/OpenCCman/issues/22) **已验两个真实宿主。** 对无行尾空格、有末尾 LF 的 10 MiB 稿件，TextEdit 和 Xcode 各三次保存都与 OpenCC 参照逐字节一致。Xcode 对含行尾空格的样本有改写。保留现有服务容量策略，帮助页推荐长稿或格式敏感稿件走文件转换。暂停测试服务提供者后，已在两个宿主触发超时并验证重试。TextEdit 在提供者恢复后、主动重试前的多时点观察仍待补齐。自然负载导致的超时和最低 macOS 尚未验证。[等待时间与实存文件](performance/services/2026-11-28-real-hosts/README.md) · [超时记录](performance/services/2026-11-28-real-hosts/late-reply.md)
- [#217](https://github.com/gewill/OpenCCman/issues/217) **恢复提示已合入。** 本机开发签名沙盒 App 在写入中和提交前强退后均保住原稿与已有目标，提交前实验所用包的精确源码提交未核实。服务探针验证了 Sequoia 副本断电重试和源卷／目标卷逻辑卸载。在开发签名沙盒 App 中，另已实测目标卷逻辑卸载：重启后恢复提醒保留旧路径，按提示切换到新挂载位置后，Finder 能找到完整的暂存正文，原稿和旧目标保持完整。iCloud 拒绝了读取中移除下载的请求。物理拔盘、读取中实际被驱逐及服务端下载失败仍待验收。[写入中强退](validation/issue-217-force-kill/recovery-notice-20261201.md) · [提交前强退](validation/issue-217-force-kill/signed-before-commit-20261202.md) · [虚拟断电](validation/issue-217-force-kill/vm-power-loss-20261201.md) · [卷断连与重挂](validation/issue-217-force-kill/volume-detach-20261201.md) · [iCloud 驱逐请求](validation/issue-217-force-kill/icloud-active-eviction-20261202.md)

### 选择合适的转换配置

- [#309](https://github.com/gewill/OpenCCman/issues/309) **已合入。** 可用选区或全文预览多种配置。预览与选用对所有用户免费，点击主页「转换」沿用现有计次规则。Mac 英文 Debug 隔离包已实测免费次数耗尽后仍能预览并选用。[工作区验收](validation/issue-309-preview/README.md) · [额度耗尽实测](validation/issue-309-preview/exhausted-quota-20261202.md) 两端候选包均已预览并选用配置。Mac 对 16,385 字节的无选区稿件显示 16 KiB 选段提示。 [候选包验收记录](https://github.com/gewill/OpenCCman/issues/309#issuecomment-7411768128)
- [#306](https://github.com/gewill/OpenCCman/issues/306) **已合入。** 来源与目标支持日文新旧汉字字形互转，四个快捷预设保留。三语说明将功能限定为汉字字形转换，保留原文语言。iPhone 与 iPad 模拟器均已从工作区实际转换并复制结果，与官方配置对照。[移动工作区双向验收](validation/issue-306-japanese/mobile-workspace-20261202.md) 两端候选包均已验证两个方向，样本中的假名、拉丁字母与数字保留。 [候选包验收记录](https://github.com/gewill/OpenCCman/issues/306#issuecomment-7411767136)

### 结果校对与本地历史

- [#307](https://github.com/gewill/OpenCCman/issues/307) **等待上游正式接口。** 截至上述日期，OpenCC 最新正式版为 1.4.2。待 1.4.3 正式发布并由 SwiftyOpenCC 导出候选接口，再复用 #27 的快照实现标注、改选与纯文本导出。[上游正式版](https://github.com/BYVoid/OpenCC/releases/tag/ver.1.4.2)
- [#28](https://github.com/gewill/OpenCCman/issues/28) **已合入。** 默认关闭，开启后只在本机保存主页成功转换的原文、结果、配置和时间，最多 20 条、合计 10 MiB、保留 7 天。支持恢复、逐条删除和清空。关闭后停止新增，已有记录继续按期清理。iPhone 模拟器上，预览选用台湾配置后编辑原文，再转换并恢复历史，已核对恢复的正文和配置。[预览与历史联动](validation/issue-309-preview/edit-history-20261203.md) iOS 模拟器已验证开关写入失败后显式重试，历史存档及当前稿件均保留。[存储与恢复验收](validation/issue-28-local-history/README.md) · [开关重试实测](validation/issue-28-local-history/retry-20261202.md) 两端候选包均在关闭记录后从历史恢复了日文测试稿的原文、结果和配置。7 天到期由注入时钟的回归覆盖，签名包自然到期、满容量和卸载仍待验。 [候选包验收记录](https://github.com/gewill/OpenCCman/issues/28#issuecomment-7411762845)

### 大文件容量扩展

- [#268](https://github.com/gewill/OpenCCman/issues/268) **1 GiB 实验入口已实现，正式开关关闭。** 移动端常规 100 MiB 入口已开放，#260 继续跟踪已接受的真机验收风险。先完成 #260 的 100 MiB 容量验收，再在低内存 iPhone 与实体 iPad 上验证扩容候选的逐任务确认、完整输出及资源占用，据实决定可开放的上限。[开放常规入口的决定](https://github.com/gewill/OpenCCman/pull/311) · [当前开关](../OpenCCman/Services/MobileFileRuntime.swift) · [10 月 1 日候选记录与待测矩阵](validation/issue-268-mobile-gib/README.md)
- [#269](https://github.com/gewill/OpenCCman/issues/269) **2／4／8 GiB 实验入口已实现，正式开关关闭。** Mac 常规上限为 1 GiB。2／4／8 GiB 为测试档位，服务层已有分档文件结果。待 #260 完成，结合 #217 的中断证据，补低内存 Mac、正式签名包与外接存储验收后再定上限。[候选说明](validation/mac-experimental-capacity-2026-10-02/README.md) · [服务层矩阵](validation/mac-experimental-capacity-2026-10-02/matrix/README.md)

### 图片输入与词库评估

- [#30](https://github.com/gewill/OpenCCman/issues/30) **已合入。** 可从 PNG、JPEG 或 HEIC 取字，先校对再送入工作区。公开混排截图已有质量与资源测量。长截图上观察到错漏，可分段裁切。已有模型时测过禁止识别器进程联网的情况，首次模型准备、iPhone 混排及长截图识别质量、实体 iPad 识别质量、两种移动设备的资源用量仍待验收。[识别基线](validation/issue-30-image-text/README.md) · [校对与转换](validation/issue-30-image-text/workspace.md) · [长截图对照](validation/issue-30-image-text/tall-screenshots.md) 两端候选包均识别出「OpenCCman QA 67」。Mac 混排样本把「鼠」读成「昆」，在校对页改正后转换得到「鼠標 軟件 QA 67」。 [候选包验收记录](https://github.com/gewill/OpenCCman/issues/30#issuecomment-7411764493)
- [#31](https://github.com/gewill/OpenCCman/issues/31) **本版评估已完成。** 已用公开名称与专业术语核对词条优先级、独立版本和并发转换。v2.4 暂缓开放词典编辑与导入，跨阶段的原文保护仍需独立处理。[样本、复验与后续条件](validation/issue-31-terminology/README.md)
- [#310](https://github.com/gewill/OpenCCman/issues/310) **本版评估已完成。** 五项能力的取舍与重新评估条件见下表。v2.4 继续采用 16 个官方配置。

### #310 可选配置与诊断能力评估（2026-12-01）

v2.4 继续提供当前 16 个官方配置。以下五项的本版交付是评估结论，均无待拆分的实现任务。核对基线为 App `7fb3a3c`、[SwiftyOpenCC 锁定版本](https://github.com/gewill/SwiftyOpenCC/tree/f5ba852583e1fce34889da71f21a644359abe398) 和 [OpenCC 1.4.2 正式版](https://github.com/BYVoid/OpenCC/releases/tag/ver.1.4.2)。

| 项目 | v2.4 决定与重新评估条件 |
| --- | --- |
| F1　jieba 分词 | 暂缓。1.4.2 的 CMake 构建共享插件，加载器按类型寻找动态库。现有 Swift 包未提供该配置。静态集成需要在 fork 中接入插件工厂及资源，并证明整篇转换与跨块流式转换一致。取得能体现分词收益的需求样本后，再做签名 iOS 原型与低内存机型测试。见 [插件构建](https://github.com/BYVoid/OpenCC/blob/ver.1.4.2/plugins/jieba/CMakeLists.txt) 与 [加载器](https://github.com/BYVoid/OpenCC/blob/ver.1.4.2/src/PluginSegmentation.cpp)。 |
| F2　CNGov 规范繁体 | 本版不纳入。这是独立维护的词表。仓库标示 Apache-2.0，2026-11-30 仍有词表修正。Web 端的四项选择包括保留简体与 jieba 的组合。出现明确使用场景后，再核对拟随包交付的每份词表来源、署名及升级方式。[词表与维护提交](https://github.com/TerryTian-tech/OpenCC-Traditional-Chinese-characters-according-to-Chinese-government-standards/tree/a862a2d608bfad0266bcb49516a7078cdb7b9d9e/t2gov) · [仓库许可证](https://github.com/TerryTian-tech/OpenCC-Traditional-Chinese-characters-according-to-Chinese-government-standards/blob/a862a2d608bfad0266bcb49516a7078cdb7b9d9e/LICENSE) · [Web 配置](https://opencc.js.org/) |
| F3　分词和各阶段输出 | 保留作维护诊断。1.4.2 的 C++ `Inspect` 与 CLI 可读取阶段结果；锁定 fork 的 C 桥及 Swift 公共接口未导出该结果。复现词组差异时可直接用 CLI，待有应用内诊断需求再设计桥接。[检查结果结构](https://github.com/BYVoid/OpenCC/blob/ver.1.4.2/src/ConversionInspection.hpp) · [fork 的 C 接口](https://github.com/gewill/SwiftyOpenCC/blob/f5ba852583e1fce34889da71f21a644359abe398/Sources/copencc/include/header.h) |
| F4　地区字形对照 | 本版不做。此功能依赖指定地区字体显示同一字形，解决的是字形观察；当前编辑器以可复制、可导出的文本为交付物。若有校对者需要分辨同一编码在不同字体中的写法，再独立评估字体可用性及体积。[Web 字形对照](https://opencc.js.org/glyphs) |
| F5　小篆配置 | 等上游正式发行后再评估。核对时最新正式版 1.4.2 的配置目录不含小篆，开发分支已出现 `s2seal`、`t2seal` 和 `seal2t`。正式发行、fork 同步后，还需核对输入输出和字体覆盖。[正式配置目录](https://github.com/BYVoid/OpenCC/tree/ver.1.4.2/data/config) · [开发分支快照](https://github.com/BYVoid/OpenCC/tree/1a06fa49541db0e24bebd6a314e4500957b28ad2/data/config) |

**F1、F3 的本机对照。** Apple M4 Pro、macOS 27.2.1、Homebrew OpenCC 1.4.2。以 UTF-8 写入「鼠标里面的软件和打印机，网络连接不好。」，不加末尾换行。对每种配置依次运行三次 `/usr/bin/time -l opencc -c <配置>.json -i input.txt -o output.txt`，每次启动新进程。两者的输出均为「滑鼠裡面的軟體和印表機，網路連線不好。」。

| 配置 | 三次进程总耗时（秒） | 三次最大常驻内存范围 |
| --- | --- | --- |
| s2twp | 0.05、0.04、0.04 | 43.7–43.8 MiB |
| s2twp_jieba | 3.49、0.30、0.32 | 242.8–243.8 MiB |

此样本仅反映桌面 CLI 进程开销，首次 jieba 耗时偏高的原因未测。该配置引用的合并词典与 HMM 模型合计 7,983,070 字节；App 安装包实际增量、iOS 静态链接、签名、移动端内存及流式一致性均未验证。用同一输入执行 `opencc --inspect -c s2twp.json -i input.txt`，返回两项 `pipelineStages`，最终 `output` 与普通转换一致。

## 规划依据（2026-10-31 原始调研）

以下为排期前的技术调研与当时的待决策事项。当前版本归属以上方里程碑为准。

- 调研日期：2026-10-31
- 代码基准：`develop` @ [`81b1baf`](https://github.com/gewill/OpenCCman/tree/81b1baf8cf21b8e339a90a2b625a60bd32cc4b74)，引擎 [`gewill/SwiftyOpenCC` @ `564b094`](https://github.com/gewill/SwiftyOpenCC/tree/564b094b2b69f2c1e907fa3d89fe6845469a4e4e)（OpenCC 1.4.2）。下文代码链接里的行号都以这两个提交为准。
- 对照对象：[官方 Web 转换器](https://opencc.js.org/converter?config=s2t)（opencc-wasm v0.13.1，页面更新日期 2026-08-23），以及同站的[配置对比](https://opencc.js.org/compare)和[字形对照](https://opencc.js.org/glyphs)页面。
- 不在本文范围：OpenCC 上游版本同步。上游 1.4.3 尚未正式发布；发布后由现有周检工作流自动提同步 PR，见 [upstream-sync.md](upstream-sync.md)。

## 1. 官方 Web 版提供的能力（2026-10-31 实测）

| 能力 | 实测情况 |
| --- | --- |
| 配置 | 「選擇配置檔」中共列出 25 个配置：<br>• OpenCC 1.4.2 官方配置 16 个：`s2t` `t2s` `s2tw` `tw2s` `s2twp` `tw2sp` `s2hk` `hk2s` `s2hkp` `hk2sp` `t2tw` `tw2t` `t2hk` `hk2t` `t2jp` `jp2t`，与上游 [`data/config@ver.1.4.2`](https://github.com/BYVoid/OpenCC/tree/ver.1.4.2/data/config) 一致；<br>• jieba 插件配置：上游放在 `plugins/jieba`，单独分发；<br>• CNGov 社区配置 4 个：`t2cngov` 系列，词典来自 TerryTian-tech，不属于官方 OpenCC。 |
| 选择方式 | 先选来源（s/tw/hk/t/jp），再选目标（s/tw/hk/t/jp），另有「轉換地域用詞 (p)」和「結巴分詞」两个开关，以及「⇄ 對換來源與目標」按钮。页面根据选择自动确定配置文件，并显示文件名。 |
| 说明提示 | 「OpenCC 標準繁體」旁边有提示，说明它是用于中间转换的标准，不是现实中通行的完整书写规范。两个 CNGov 选项也各有说明。 |
| 候选字 | 开启后，有多个可选转换结果的字词会加下划线。点开后列出原字、默认项（标「預設」）和其他候选，可以手动改选。实测 `s2t` 把「一台几」转成「一臺幾」，「幾」被标出，可改选为「几」。 |
| 显示差异 | 在原文和结果两侧，成对高亮被替换的字词。 |
| 查看分词结果 | 页面有这个开关，对应 opencc-wasm 的 `inspect()`，返回分词结果和每个阶段的输出。本次实测没有看到分词边界的显示，**未核实**。 |
| 其他 | 清空、复制、转换状态提示。URL 只记录 `?config=`，不包含文本。没有文件上传、批量转换或自定义词典的界面。 |
| 配置对比页 | 对同一段文本一次运行全部 29 种配置，用表格列出结果。 |
| 字形对照页 | 输入单字，根据 OpenCC 字表找出相关字，用 Noto 字体的简体、香港、繁体、日文字形并排显示。 |
| 隐私 | 全部转换在浏览器本地完成。 |

## 2. OpenCCman 现状

### 2.1 转换配置

- 设置只有三个维度：目标语言（简体/繁体）、异体字标准（OpenCC/台湾/香港）、地域用词（不转换/台湾）。见 [ConversionConfiguration.swift:28-48](../OpenCCman/Model/ConversionConfiguration.swift#L28-L48)。
- **目标选简体时一律返回 `.simplify`，也就是固定用 `t2s`**，此时异体字和地域用词两个控件被禁用。见 [ConversionConfiguration.swift:10](../OpenCCman/Model/ConversionConfiguration.swift#L10) 和 [WorkspaceComponents.swift:60-65](../OpenCCman/View/WorkspaceComponents.swift#L60-L65)。
- 实际能用到 7 个配置：
  - 官方配置：`t2s`、`s2t`、`s2tw`、`s2twp`、`s2hk`；
  - 兼容配置：`legacy-s2t-tw-idiom`（OpenCC 繁体 + 台湾词组）和 `legacy-s2hk-tw-idiom`（**香港字形 + 台湾词组**）。
  
  代码注释见 [ChineseConversionService.swift:30-31](../OpenCCman/Services/ChineseConversionService.swift#L30-L31)，选项到配置的对应关系见引擎的 [ConfigurationName.swift](https://github.com/gewill/SwiftyOpenCC/blob/564b094b2b69f2c1e907fa3d89fe6845469a4e4e/Sources/OpenCC/ConfigurationName.swift)。
- 4 个预设：简体 / 繁体·OpenCC / 台湾正体＋台湾词组 / 香港繁体。见 [ConversionConfiguration.swift:50-66](../OpenCCman/Model/ConversionConfiguration.swift#L50-L66)，三语文案见 [zh-Hans Localizable.strings:62-72,155-159](../OpenCCman/zh-Hans.lproj/Localizable.strings#L62-L72)。
- 其他入口使用同一套配置：
  - macOS 服务读取当前保存的三个维度设置，见 [AppDelegate.swift:339-343](../OpenCCman/AppDelegate.swift#L339-L343)；
  - Shortcuts 只开放 4 个预设，见 [ConvertTextIntent.swift:5-28](../OpenCCman/Services/ConvertTextIntent.swift#L5-L28)（#26）。
- 商店描述写明「简体输出不等于完整的台湾词汇反向转换」，见 [2.1 商店描述回读](release/metadata-2026-09-30/readback/ios/version/2.1/zh-Hans.json)。这条说明正是因为简体方向固定用 `t2s`。

### 2.2 引擎（SwiftyOpenCC @ 564b094）

- **公开 API 只有 `Options` 的 5 个选项位**：`traditionalize`、`simplify`、`twStandard`、`hkStandard`、`twIdiom`。按配置名构造转换器的初始化方法是 `internal`，外部不能调用。见 [ChineseConverter.swift:36-57,71](https://github.com/gewill/SwiftyOpenCC/blob/564b094b2b69f2c1e907fa3d89fe6845469a4e4e/Sources/OpenCC/ChineseConverter.swift#L36-L71)。
- **`Options` 可表达的 14 种模式**：都已支持流式转换（[README](https://github.com/gewill/SwiftyOpenCC/blob/564b094b2b69f2c1e907fa3d89fe6845469a4e4e/README.md) 写明「All 14 existing option modes are supported」）。其中 `tw2s`、`tw2sp`、`hk2s`、`t2tw`、`t2hk` 引擎和流式转换都能用，只是 App 没有开放。
- **另外 6 个官方配置**：`s2hkp`、`hk2sp`、`tw2t`、`hk2t`、`t2jp`、`jp2t`。它们的配置文件和词典已经打进资源包（`Resources/Official/*`，全部资源约 1.21 MB），但 `Options` 表达不了这几种配置。
- **C 桥接口**：`CCConverterCreateWithConfig(configPath, dictionaryDirectory, …)` 可以接受任意配置文件路径，见 [header.h:23](https://github.com/gewill/SwiftyOpenCC/blob/564b094b2b69f2c1e907fa3d89fe6845469a4e4e/Sources/copencc/include/header.h#L23)。
- **候选与歧义标注**：`ConversionCandidates.cpp` 和 `ConversionAmbiguities.cpp` 已经参与编译（[Package.swift:27-28](https://github.com/gewill/SwiftyOpenCC/blob/564b094b2b69f2c1e907fa3d89fe6845469a4e4e/Package.swift#L27-L28)），但没有通过 C 桥导出。上游 NEWS 写明，这两个 API 在 1.4.2 中位于不对外安装的私有头文件，1.4.3 才转为正式公开 API。
- **分词插件**：`PluginSegmentation.cpp` 也参与编译，但没有打包 jieba 插件和它的词典。

### 2.3 付费、大文件与系统下限

- 免费用户每天可在主页转换 12 次，见 [IAPManager.swift:9](../OpenCCman/IAPManager.swift#L9)。Pro 权益包括去广告、不限次数和 Mac 大文件转换，见 [IAPManager.swift:23-36](../OpenCCman/IAPManager.swift#L23-L36)。切换预设、导入导出不计次；Shortcuts 免费且不计次（#26）。
- Mac 大文件转换已开放（[MacLargeFileCoordinator.swift:33](../OpenCCman/Services/MacLargeFileCoordinator.swift#L33)），单个文件上限 1 GiB（[FileConversionPolicy.swift:10](../OpenCCman/Services/FileConversionPolicy.swift#L10)）。iOS 大文件转换仍关闭（[MobileFileRuntime.swift:10](../OpenCCman/Services/MobileFileRuntime.swift#L10)，见 #260）。
- 最低支持 iOS 15 / macOS 12。

## 3. 差距对照

| # | 官方 Web 能力 | OpenCCman 现状 | 价值 | 成本 | 主要风险 |
| --- | --- | --- | --- | --- | --- |
| G1 | 繁→简区分来源地区：`tw2s`、`tw2sp`、`hk2s` | **无**，简体固定用 `t2s` | 高：可以去掉商店描述里的限制说明；`tw2sp` 能把「軟體」转成「软件」 | 低：引擎和流式转换已支持，只改 App | 老用户保存的「简体」设置必须仍用 `t2s`；界面要从「禁用」改为可选来源；三语文案 |
| G2 | 香港地域用词：`s2hkp`、`hk2sp` | **无**。现在的「香港 + 地域用词」实际是香港字形加**台湾**词组（兼容配置） | 中高 | 中：fork 需要新增按配置名构造的 API | 改变现有组合的含义会改变老用户的输出；fork 的 CI 和测试数据要同步更新 |
| G3 | 繁↔繁地区标准互转：`t2tw`、`t2hk`、`tw2t`、`hk2t` | **无** | 中：适合港台稿件互改、统一字形 | `t2tw`、`t2hk` 成本低；`tw2t`、`hk2t` 成本中，需要 G2 的 API | 需要「来源 × 目标」的选择方式，界面改动大 |
| G4 | 日文新旧字体：`t2jp`、`jp2t` | **无** | 低到中，受众窄 | 中：需要 G2 的 API，词典已在包内 | 涉及产品定位，需说明这不是翻译 |
| G5 | 来源 × 目标选择、对换按钮、显示配置名 | **部分**：只有目标和两个附加选项 | 中 | 中 | 与 #45、#50、#279 等布局 Issue 交叉；VoiceOver 和大字号要重新验收 |
| G6 | 显示差异 | **无**，由 **#27** 承接 | 高 | 已规划 | 不重复建 Issue |
| G7 | 候选字：标出可选结果并手动挑选 | **无** | 中高：可以修正「一台几」被转成「一臺幾」这类误转 | 中高 | 相关 API 要到 1.4.3 才正式公开；需要和转换结果的快照绑定；iOS 15 上弹出层的表现；不能只用颜色表示状态 |
| G8 | 多配置对比 | **无** | 中 | 低到中 | 每个转换器冷启动约 31 ms（[迁移记录](https://github.com/gewill/SwiftyOpenCC/blob/564b094b2b69f2c1e907fa3d89fe6845469a4e4e/docs/opencc-1.4.2-migration.md)），需要限制文本长度 |
| G9 | 查看分词和各阶段输出 | **无** | 低，主要用于诊断 | 中 | 官方页面效果未核实 |
| G10 | jieba 分词 | **无** | 低到中 | 高 | 插件通过 dlopen 动态加载，iOS 签名受限；词典 5–11 MB；流式转换不支持 |
| G11 | CNGov 通用规范汉字表繁体 | **无** | 低 | 中 | 不是官方词典，许可证和维护情况未核实 |
| G12 | 区域字形对照 | **无** | 低 | 中 | 与转换主线无关 |
| G13 | 自定义转换表 | **无**，由 **#31** 承接 | — | — | `CCConverterCreateWithConfig` 可接收生成的配置文件，可作为 #31 的技术输入 |
| G14 | 复制、清空、本地处理 | **有**（复制结果见 [WorkspaceComponents.swift:247](../OpenCCman/View/WorkspaceComponents.swift#L247)） | — | — | — |
| G15 | URL `?config=` | 无 | 低 | — | 不建议做；自动化场景已由 Shortcuts 覆盖 |
| — | 文件、大文件、系统服务、全局快捷键、Shortcuts | **官方 Web 没有，App 领先** | — | — | 开放新配置时，这些入口要同步覆盖 |

## 4. 分阶段计划

以下约定适用于每一条：

- 分支、PR 与留证按 [分支规范](BRANCHING.md) 及其链接的共享规范执行；默认不附前后截图或录像，下列条目验收中写明的除外。
- 保持 iOS 15 / macOS 12 的最低支持版本。
- 英文、简体、繁体三种语言同步更新；繁体用词遵循 dev-standards 的 `zh_hant_terminology_guide.md`。
- 涉及引擎的改动先在 fork 通过 CI，再更新 App 引用的引擎 revision。

### 近期：引擎已具备或只需小改

**N1　繁→简按来源地区转换（`tw2s` / `tw2sp` / `hk2s`）**

- 目标：选简体输出时，可以指定原文是台湾还是香港繁体，以及是否转换台湾地域用词。
- 范围：
  - 修改 `ConversionConfiguration` 的映射，目标为简体时启用并改写这两个控件的含义；
  - 服务、全局快捷键、Mac 大文件转换随之生效；
  - 更新商店描述中的限制说明和 What's New。
- 非目标：扩展 Shortcuts 预设（见 M4）。
- 依赖：无。
- 验收：
  - 新配置的输出与 SwiftyOpenCC 同版本官方测试用例一致；
  - 已保存的「简体」设置升级后仍用 `t2s`，输出逐字节不变；
  - 编辑器、服务、全局快捷键、大文件四个入口在相同设置下输出一致；
  - 三语文案齐全；默认字号、XXXL 和 VoiceOver 下可以操作。
- 状态（2026-11-12）：#323 实现，#330 补齐 Mac 四个入口的实测，#333 把 Mac 帮助与快捷键设置改为推荐用「服务」原位替换，都已合入 develop，尚未发布。iPhone、iPad、Mac 的切换录像都已补齐，关闭标准各项都有对应证据；商店描述与 What's New 随下一版提交。见 [#303 验收记录](validation/issue-303-simplified-source/README.md)。

**N2　SwiftyOpenCC 开放全部 16 个官方配置（在 fork 仓库实施）**

- 目标：新增按官方配置名构造转换器的公开 API，覆盖 `s2hkp`、`hk2sp`、`tw2t`、`hk2t`、`t2jp`、`jp2t`。
- 范围：
  - 新增公开的配置枚举和对应的构造方法；
  - 新增配置要么支持流式转换，要么在流式调用时明确报错；
  - 补充测试数据和 CI。
- 非目标：jieba、CNGov、小篆等非官方或未发布的配置；本条不升级 OpenCC。
- 依赖：无。词典已在包内，包体不增加。
- 验收：
  - 16 个配置的输出都与上游 1.4.2 命令行工具一致；
  - 原有 `Options` API 的行为和源码兼容性不变；
  - 流式转换与整段转换的结果逐字节一致；
  - App 更新引擎 revision 后，macOS 和 iOS 两端都能构建通过。

**N3　香港地域用词，并决定兼容组合的处理方式**

- 目标：提供 `s2hkp` / `hk2sp`。
- 范围：先确定第 6 节问题 3（兼容组合怎么处理），再调整「地域用词」选项、受影响的预设和文案。
- 非目标：「台湾正体＋台湾词组」预设的输出保持不变。
- 依赖：N2。
- 验收：
  - 输出与官方配置一致；
  - 已保存的兼容组合按确定的方案迁移，或保持原样；
  - 四个入口输出一致，三语文案齐全。
- 状态（2026-11-12）：按维护者决定，香港标准 + 地域用词改用 `s2hkp`，简体原文为香港时提供 `hk2sp`；「OpenCC 繁体 + 台湾词组」保持原样（维护者确认；以后统一为官方配置时迁到 `s2twp`）。实现见 #337，已合入 develop，尚未发布。Mac、iPhone、iPad 的前后截图和切换录像、模拟器上的升级样本，以及 Mac 上编辑器、服务、全局快捷键、大文件与批量的实际运行都已补齐，关闭标准各项都有对应证据。见 [#304 验收记录](validation/issue-304-hk-phrases/README.md)。

### 中期：需要调整界面模型，或依赖上游正式 API

**M1　「来源 × 目标」选择方式和对换按钮**

- 目标：补齐 `t2tw`、`t2hk`、`tw2t`、`hk2t`，交互与官方 Web 一致，可以选择是否显示配置名。
- 范围：设置面板与侧栏、预设映射、已保存设置的迁移；对换按钮的行为（是否同时交换原文和结果）待定。
- 非目标：布局框架本身。
- 依赖：N1–N3。
- 验收：
  - 每一种合法组合都对应唯一的官方配置；
  - 来源和目标相同等不合法组合不能选，或给出说明；
  - 老用户的设置迁移后输出不变；
  - iPhone、iPad、Mac 都有截图和录像，并覆盖 VoiceOver 和键盘操作。

**M2　日文新旧字体（`t2jp` / `jp2t`）**

- 排期：v2.4，产品范围已于 2026-12-01 确认。
- 范围：作为 M1 中的来源和目标，不新增预设。
- 验收：输出与官方配置一致；文案说明这是汉字字形转换，不是翻译。

**M3　候选字**

- 目标：在结果中标出有多个可选转换的字词，用户可以改选；复制和导出使用改选后的文本。
- 范围：
  - fork 导出 `ConvertWithAmbiguities` 和 `GetAllConversions`；
  - 编辑器显示标注和候选列表，支持键盘和 VoiceOver；
  - 改选结果与本次转换的快照绑定。
- 非目标：把改选结果写进词典（属于 #31）、跨文档记住改选、大文件。
- 依赖：
  - 建议等上游 1.4.3 正式发布，由周检自动同步后再做；
  - 与 #27 共用转换快照模型，建议先完成 #27。
- 验收：
  - 上游 NEWS 中的多结果示例（如「升平」）能被标出，候选顺序与上游一致；
  - 编辑原文或切换配置后，旧的标注失效；
  - 复制和导出的文本不含任何标记；
  - 记录主线程耗时。

**M4　系统入口支持新配置**

- 范围：Shortcuts 的参数从 4 个预设扩展到新的配置选择；同时更新服务菜单的说明。
- 依赖：在 #26 关闭后进行，不扩大 #26 首版的范围。
- 验收：
  - 输出与编辑器在相同设置下逐字节一致；
  - 用户已保存的、使用旧预设的快捷指令继续可用。

**M5　多配置对比预览**

- 目标：对当前原文或选中的片段，一次列出所有适用配置的结果，可以一键把某个配置设为当前配置。
- 范围：限制输入长度，在后台计算，可以取消。
- 依赖：M1。
- 验收：
  - 每个结果与单独使用该配置转换的结果一致；
  - 超出长度时有明确提示；
  - 三语文案齐全。

### 远期：仅评估，默认不做

| 编号 | 条目 | 建议 |
| --- | --- | --- |
| F1 | jieba 分词 | 只做评估：静态链接 cppjieba 的可行性、包体增量、冷启动和内存、流式转换支持。没有明确的用户需求前不实现。 |
| F2 | CNGov 通用规范汉字表繁体 | 先核实许可证和维护情况；默认不纳入。 |
| F3 | 查看分词和各阶段输出 | 只考虑作为诊断功能。 |
| F4 | 区域字形对照 | 与转换主线无关，默认不做。 |
| F5 | 小篆等 seal 配置 | 上游的实验性配置且尚未发布，等正式版再评估。 |

### 对现有 Issue 的补充（建议发评论，不新建 Issue）

- **#27**：差异显示可以参考官方 Web 的成对高亮；M3 的候选字会复用 #27 的转换快照。
- **#31**：C 桥的 `CCConverterCreateWithConfig` 可以接收运行时生成的配置文件，配合 OpenCC 的文本词典格式使用；接口可参考 opencc-wasm 的 `CustomConverter`。
- **#26**：说明 M4 是后续工作，不扩大 #26 首版的范围。

## 5. 查重结果

2026-10-31 用 `gh issue list --state all --search` 查过以下关键词：OpenCC、配置、config、词典、dictionary、jieba、分词、diff、差异、候选、日文、香港、台湾、tw2s、反向、自定义、preset、Shortcuts，以及 Issue 正文中的 `opencc-plan-follow-up` 标记。

- 已有 Issue，直接引用：#27、#31、#26、#25、#29、#30、#28、#256、#260、#268、#269、#11。
- 没有找到重复的条目：N1–N3、M1–M5、F1–F5。

## 6. 未核实事项与待决策问题

### 未核实

1. 官方 Web 的「查看分词结果」是否真的显示分词，实测未见效果。
2. N2 新增的 6 个配置能否直接在 fork 的流式转换中使用。
3. 1.4.2 源码中的 `ConversionInspection` 能否在 fork 中直接调用。
4. jieba 在 iOS 上的打包方式和实际体积；CNGov 词典的许可证。
5. 用户对香港词组和日文字形的实际需求，目前没有数据。

### 待决策

1. **产品模型**：继续以预设为主、只补 N1–N3，还是推进到 M1 的「来源 × 目标」选择方式？
2. **付费**：多配置预览已确认对所有用户免费，预览及选用配置不计次。新配置、候选字的其他权益仍单独决定。建议配置本身免费，与现有预设一致。
3. **兼容组合**：「香港字形 + 台湾词组」和「OpenCC 繁体 + 台湾词组」是否保留？如果改用 `s2hkp`，老用户的输出会变化。（2026-11-11 已决定：「香港字形 + 台湾词组」迁移到 `s2hkp`，「OpenCC 繁体 + 台湾词组」保持原样，见 #304。）
4. **日文新旧字体**：已决定在 v2.4 提供两个方向，仅处理字形。
5. **候选字**是等上游 1.4.3 正式发布，还是先基于 1.4.2 的私有 API 做原型？
6. **Issue 归属与版本**：N2 的 Issue 建在本仓库还是 gewill/SwiftyOpenCC？其余条目分别排进哪个版本？
