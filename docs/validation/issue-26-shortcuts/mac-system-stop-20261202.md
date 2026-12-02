# Mac 系统快捷指令停止与随后重跑

2026-12-02，macOS 27.2.1，在系统 Shortcuts 的 QA 编辑器窗口 `A540E461-0FDB-414B-B5BF-3D3B5FFE83EB` 执行 Run → Stop，再重跑同稿和短稿。本记录只交付本次系统停止及恢复观察，不将系统停止等同于转换引擎中途取消。

## 安装包与输入

事后独立重读 `/Applications/OpenCCman.app/Contents/Info.plist`，版本为 **2.4（66）**，主程序 `/Applications/OpenCCman.app/Contents/MacOS/OpenCCman` 的 SHA-256 为 `de766bad1950c5599a9bcfb1c3f8bdd98cedaf9902b2880fb01896949f527e0a`。未独立确认该已安装包的构建提交、分发来源或签名类型，不以文档分支基线 `baa60dd` 代表该包源码。

大稿由「头发和干杯。」重复 350,000 次再加 LF 构成，UTF-8 为 **6,300,001 字节**。可独立复算：

```python
import hashlib
text = ("头发和干杯。" * 350000 + "\n").encode("utf-8")
assert len(text) == 6300001
print(hashlib.sha256(text).hexdigest())
```

输入 SHA-256 为 `a0c3c471098761eaa2888d41c6743426299ff6c60ed87f1f678a96f64f46eb2d`。短稿按现场记录为 16 UTF-8 字节，本记录未独立取得其全文，不能据此重建或验证具体用字。

## 实际观察

| 本机时间（Asia/Taipei） | 操作及观察 | 可确认的边界 |
| --- | --- | --- |
| 12:56:58–12:57:00 | 大稿 Run 后点击 Stop；12:57:00 Run 按钮恢复，没有结果。日志 12:56:59.525 记录 `reason: userCancelled`，随后为 `Task cancelled`。 | 首轮日志没有观察到 `ConvertChineseTextIntent.perform()` 入口，不能声称 C++ 转换已经开始或在中途被取消。 |
| 12:57:09–12:57:11 | 同稿重跑。日志 12:57:09.914 调用 `perform()`，12:57:10.065 返回，转换动作 `error: false`；下游 Count 随后报 `Unable to decode file contents`。 | 转换动作返回不等于整条快捷指令成功。返回全文未核对，不计为大稿输出正确性通过，也不归因于转换器损坏文本。 |
| 12:58:48–12:58:49 | 换 16 字节短稿重跑；转换动作及下游 Count 均无错误，编辑器显示字符计数 6。 | 证明本次停止后仍能再次完成短稿工作流；计数不证明具体转换用字或输出逐字节正确。 |

Run／Stop／结果计数来自现场编辑器观察；日志中的正文与 Count 输出均为 `<private>`，不能仅靠日志还原现场输入或数值。上述观察不替代系统传参容量、连续运行矩阵、主页隔离、计次、真机、最低系统或分发包验收。

随后另一次运行已通过系统 Save File 保存同稿，并完成全文字节核对；直接读取已验证繁体文件的 Count 对照仍报错，见[后续保存与对照](mac-system-output-20261202.md)。这是新一轮证据，不追溯把本表 12:57 返回全文未核的状态改为通过。

## 原始证据与复核

本机原始日志保存在 `~/Library/Application Support/Codex/ui-evidence/OpenCCman/26-intent-bytes-20261202/`，没有上传：

| 文件 | SHA-256 |
| --- | --- |
| `shortcuts-cancel.log` | `2348917312b9aa2039a453d59be785f31044019ee6bcd7205e628b3fdbb7cb01` |
| `shortcuts-control.log` | `abccc336a95b75ce06790f0d3007b5819b8bf0ab3f70bde94fac24f1127e8d1c` |

本轮文档复核重读以上日志、安装包版本及主程序哈希，复算大稿字节和哈希，检查相对链接及 `git diff --check`。没有新增 App 构建、UI 自动化或全量测试，不关闭 #26，也不新增容量或取消能力承诺。
