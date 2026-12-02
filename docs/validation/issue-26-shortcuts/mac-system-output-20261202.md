# Mac 快捷指令长稿保存与 Count 对照

2026-12-02，macOS 27.2.1，同一专用系统捷径。本轮将末尾 Count 改成系统 **Save File**，现场画面确认其输入 chip 为 **Convert Chinese Text**，随后独立读取保存的全文。没有修改 App 代码。

## 输入、安装包与全文对照

输入为「头发和干杯。」重复 350,000 次再加 LF，UTF-8 为 **6,300,001 字节**，SHA-256 为 `a0c3c471098761eaa2888d41c6743426299ff6c60ed87f1f678a96f64f46eb2d`，配置为默认 OpenCC 繁体（s2t）。

事后重读 `/Applications/OpenCCman.app`：Info.plist 为 **2.4（66）**，主程序 `Contents/MacOS/OpenCCman` SHA-256 为 `de766bad1950c5599a9bcfb1c3f8bdd98cedaf9902b2880fb01896949f527e0a`，与先前停止实验读数一致。未独立确认该安装包的源码提交、签名类型或分发来源。

13:27 的 Run 中，日志记录 `perform()` 于 13:27:37.727 调用、13:27:37.873 返回，转换动作 `error: false`。系统保存的 TXT 严格 UTF-8 解码成功，**6,300,001 字节**完全等于独立期望「頭髮和乾杯。」重复同样次数并加末尾 LF，SHA-256 为 `b71ffbd3fa02c7646be44cf3259baeaf114bdc7373551f88e7b9bcbc13d8444d`。

独立复算先用 OpenCC CLI **1.4.2** 的 `s2t`（含 `--include-tofu-risk-dictionaries`）转换单句「头发和干杯。」，确认输出为「頭髮和乾杯。」，再重复输出单句 350,000 次并加 LF，与保存文件逐字节比较。此处没有把 CLI 对整份大稿的流式输出作为期望；本机整稿 stdin 试算在字节 2,097,099 首次出现差异，其原因当时未在本任务调查，不能宣称整稿 CLI 结果一致。

2026-12-03 补充定位：同一 1.4.2 的 CLI 以 stdin、`-i` 文件及 `--noflush` 读取这份原稿，均与手工复现的 1 MiB 读块／保留 16 码点窗口结果相同，在分块处破开「干杯」，首差异仍为字节 2,097,099。相同版本 libopencc 整段转换、锁定 App 引擎的整段与流式参照，以及本节已保存的系统输出，均等于原有重复单句预期。因此该样本不能直接以 CLI 大稿输出作逐字节 oracle；这不否定原系统保存结果。另四份 10 MiB Services 参照的同版本 libopencc 整段复核均与既有预期相等。本机报告为 `~/Library/Application Support/Codex/ui-evidence/OpenCCman/26-cli-fulltext-reference-20261203/repeated-phrase.json` 和 `services-10mib.json`，本次只读核对报告，未重跑上述长稿。

## 不经过转换动作的 Count 对照

13:31 直接读取以上已验证的繁体文件 → **Get Text** → **Count Characters**。现场确认 Count 输入 chip 为 **Text**。日志显示文件读取及 Get Text 均无错误，Count 仍报 `Unable to decode file contents`（`WFCountActionErrorDomain` 1001）。此轮没有执行 OpenCCman 转换动作。

该错误在本样本中无需转换动作也能出现，不能据此认定转换返回值损坏。本实验未定位 Count 内部原因，不能推广为所有文件、系统版本或输入规模的规律。13:30 首次对照仍引用已移除的转换变量，排除该次；`control.log` 不作为有效对照。

[先前停止与重跑记录](mac-system-stop-20261202.md)中的 12:57 返回全文当时未核，本次是随后一次独立运行的保存与全文验证，不能追溯证明先前那次返回的字节。

## 本机证据与复算

原件位于 `~/Library/Application Support/Codex/ui-evidence/OpenCCman/26-shortcuts-output-20261202/`，没有上传。`saved/` 中唯一 TXT 是系统保存原件，`verification.json` 记录本次独立复算结果。

| 文件 | SHA-256 |
| --- | --- |
| `run-save.log` | `0f67272c1645d55ebef1cdcf9f25634acd028fef9e54b7cd4dc7720ad189e1c2` |
| `connected-count.log` | `da3803848b9168d7b5c076ce9ffab7c44df2ff2447e324bb3624ad3800426e8d` |
| `saved/*.txt`（唯一文件） | `b71ffbd3fa02c7646be44cf3259baeaf114bdc7373551f88e7b9bcbc13d8444d` |

复算先核对 `opencc --version` 为 1.4.2，再用 Python `subprocess.run(["opencc", "--include-tofu-risk-dictionaries", "-c", "s2t"], input="头发和干杯。".encode(), stdout=subprocess.PIPE, check=True)` 取得单句，按上述次数构造期望；将其与保存文件 `read_bytes()` 比较，并严格 UTF-8 解码及计算 SHA-256。

本轮只复核日志、文件全文与摘要、安装包读数、文档链接及 `git diff --check`，没有新增 App 构建、UI 自动化或全量测试。不承诺通用系统容量阈值，不替代真机、最低系统、其他配置及分发包验收，也不关闭 #26。
