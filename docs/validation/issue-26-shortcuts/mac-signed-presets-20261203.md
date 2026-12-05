# Mac 签名包四预设与零主页扣次

2026-12-02 夜间至 12-03，在 macOS 27.2.1（26B131）、系统 Shortcuts 和同一现装 TestFlight **OpenCCman 2.4（66）** 上，用既有专属 `OpenCCman 2.1 Boundary QA` 运行合成短稿。没有执行主页转换。本记录补充系统动作结果与锁定引擎参照，不代表已完成同包工作区逐字节对照，也不关闭 #26／#308。

## 安装包与参照

正式 Bundle ID 为 `org.gewill.OpenCCman`，Team ID 为 `RLK76T8Y89`。主程序 SHA-256 为 `de766bad1950c5599a9bcfb1c3f8bdd98cedaf9902b2880fb01896949f527e0a`，与[此前系统实验](mac-system-output-20261202.md)一致。本轮 `codesign --verify --deep --strict` 通过，签名链显示 TestFlight Beta Distribution；没有独立确认该安装包的源码提交。

参照使用独立命令行小程序，直接调用锁定 fork SwiftyOpenCC `f5ba852583e1fce34889da71f21a644359abe398` 的 `ChineseConverter(configuration:)`。依赖 checkout 精确 SHA 已核对；没有用 App 输出构造预期，也没有升级引擎或构建新 App。

## 系统短稿结果

文件先由系统 Get File／Get Text 传给 Convert Chinese Text。以下 Swift／Python 转义表示同一 **82 字节 UTF-8** 输入。包含 CRLF、独立 CR、分解形式重音、Emoji、Tab、两个尾空格及末尾 LF；本轮不含 BOM 或 NUL。

```python
source = "Q26 头发和干杯。鼠标软件台湾。裏裡滑鼠\r\nEmoji 🧪 e\u0301\r尾部\t  \n"
```

四个预设均在系统编辑器实际选择、运行并返回完整可见短稿。CUA `getAXState` 返回的结果文本按 Unicode 标量读回，再编码为 UTF-8，与上述 fork 的独立输出比较：

| 系统预设 | 锁定参照配置 | 读回字节数 | UTF-8 SHA-256 | 比较 |
| --- | --- | ---: | --- | --- |
| Simplified Chinese | `t2s` | 82 | `a11002f92641771b3c53b975007ee8c4b2db9d86d88aa7fdb1a702bfe825acbc` | 相等 |
| Traditional · OpenCC | `s2t` | 82 | `0bcf7c6f434e3b9b6014804307272db0ef3bc5dc7485e5d873803dc5550968a9` | 相等 |
| Taiwan · Standard + Idioms | `s2twp` | 82 | `9e724555e18131364f8496cfe45f49ba3de9eee2fe6f7f95b5522429304f21b2` | 相等 |
| Hong Kong · Traditional | `s2hk` | 82 | `d261a49a1c83add4ca8b68f074341d3d6281d9444ab4e1c7aff228fd6b22994e` | 相等 |

这是 **系统结果 → 辅助功能文本 → Unicode → UTF-8** 的桥接比较，不是系统 Save File 保存原件的字节证明，不扩大到长稿、所有输入或工作区导出。82 字节样本不涉及下述 CLI 大稿分块边界。

尝试在同一 QA 链后接系统 Save File，分别用询问位置和显式本机专属目录，均在保存阶段等待，未取得文件，已停止。`shortcuts run <专属 QA> -o <全新本机文件> --output-type public.utf8-plain-text` 也在 20 秒超时后结束，无输出文件。这些尝试不计为保存成功，也没有为此访问主机剪贴板、个人 iCloud 文件或新增权限。

## 工作区、次数与恢复

运行前后，正式 App 工作区均为原文空白、结果空白及其提示文字，转换和导出按钮不可用，没有个人稿件。正式偏好读数 `isPro=false`，次数表始终仅有历史日期的 2 次记录，本次运行跨午夜后也没有新增当天记录。可确认的是本轮四个系统动作在未耗尽的免费状态下没有增加主页计数；**不能据此证明额度耗尽仍可运行**。未改真实权益、计数或账户，没有执行主页 Convert。

原升级基线 `OpenCCman Build 58 Signed QA` 始终未编辑。动作数据运行前后逐字节相等，SHA-256 均为 `0295b871a11d69660cfa90ad35ed10a074bff78241209c403dfd5dfee6e9e27c`；正式 Bundle ID、Intent 标识和 `preset=traditional` 保持。未重新运行它，不把此项当作 #308 新配置扩展后的升级验收。

Boundary QA 的修改前动作 blob 已在仓库外保全。UI Undo 已恢复原四动作、UUID 和输入连线，最终不保留临时 Save File。恢复后唯一结构差异是默认预设由省略字段变为显式 `preset=traditional`，语义相同；因此**不宣称 Boundary QA 已逐字节恢复**。没有直接修改 Shortcuts 数据库，没有创建新捷径或操作非 QA 捷径。合成输入位于原专属设施的本地路径，原路径本轮开始时不存在，后续同包对照仍需它，暂保留。

本机证据位于 `~/Library/Application Support/Codex/ui-evidence/OpenCCman/26-signed-presets-20261202/`，包括前后偏好、两条 QA 动作 blob、原文、锁定参照程序和日志、四项 AX 标量读回、比较表、CLI 超时与系统运行日志。原件未上传、未加入 Git。

## 未完成边界

本次系统动作 UI 仅实际查看英文；正式 App 工作区空状态为简体中文，不能据此算作动作三语验收。尚待同一签名 App 工作区实际输出对照，以及真实免费额度耗尽、其他动作语言、真机、最低动作系统与最终升级路径验收。主页四次真实转换仍等待单独决定，本记录不改变其状态。
