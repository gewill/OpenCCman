# Mac 系统文件链与前导 U+FEFF

2026-12-02，macOS 27.2.1。系统 Shortcuts 的 **Get File → Get Text → Convert Chinese Text → Save File** 使用默认 OpenCC 繁体。事后核对 `/Applications/OpenCCman.app` 为 2.4（66），主程序 SHA-256 为 `de766bad1950c5599a9bcfb1c3f8bdd98cedaf9902b2880fb01896949f527e0a`；未独立确认该包构建提交或分发身份。本轮没有修改 App 实现。

## 最小样本与结果

以下 Python 字符串编码为 UTF-8 后是 80 字节；开头为 `EF BB BF`，中间有 NUL，末尾为 Tab、两个空格和 LF：

```python
source = "\ufeffQ26 头发\r\n鼠标\r里面\ne\u0301 👩🏽‍💻\0干杯\u2028软件\u2029二极管\t  \n"
expected = "\ufeffQ26 頭髮\r\n鼠標\r裏面\ne\u0301 👩🏽‍💻\0乾杯\u2028軟件\u2029二極管\t  \n"
assert len(source.encode()) == len(expected.encode()) == 80
```

| 路径 | 实际结果 |
| --- | --- |
| 当前源码真实 `ConvertChineseTextIntent.perform()`，直接传入上述 Swift String | 返回完整 80 字节，与独立字面量 expected 逐字节一致，包括前导 U+FEFF。 |
| 安装包的系统转换文件链 | Save File 输出 77 字节，恰好等于 `expected.encode()[3:]`。除了前导 `EF BB BF`，NUL 后文字、CRLF、CR、LF、U+2028／U+2029、分解形式 é、Emoji 和尾部空白均逐字节正确。 |
| Get File → Get Text → Save File 对照 | 完整生命周期日志确认三个动作均执行并无错误。`control/input.txt` 与原始 80 字节相同。另一次仅 Get File → Save File 的 `file-only/raw.txt` 也相同。 |
| Get File → Get Text → 系统 Replace Text（Q26 → R26）→ Save File | 四个动作均执行且无错误，没有 OpenCCman 动作。77 字节输出恰好等于原始输入去掉前三字节并执行 Q26 → R26，其余字节全部相同。 |

最终复核使用完整 `RunningLifecycle` 日志：转换链四个动作、Get Text 控制链三个动作和 Replace Text 链四个动作都逐项开始并 `finished ... error: false`。旧筛选日志曾漏掉真实的 Get Text 类 `WFCoercionAction`（标识 `is.workflow.actions.detect.text`），因此不能用旧摘要缺行认定该动作没有运行。

连线由 `app-save-actions.plist`、`text-control-actions.plist`、`replace-actions.plist` 的 UUID 独立核对：Get Text 接转换／Replace Text，后者结果接 Save File；无转换对照由 Get Text 直接接保存。转换保存于 15:18:21 完成，Get Text 控制链保存完成为 15:26:16，Replace Text 链保存完成为 15:48:04。控制文件 mtime 沿用源文件的 15:03，不能当成运行时间。

无 App 的 Replace Text 链也复现前导 BOM 省略，说明该现象不需要 OpenCCman 转换动作即可出现。Get Text 直接接保存仍可保留原文件表示及字节，不能据此推断经过字符串参数转换时也相同；没有采样各阶段真实字符串，不能定位是哪一个动作或类型强制转换移除了前导字符。

两层证据说明：直接传入的真实 Swift String 可保留前导字符；本次系统文件链没有保留该文件的前导三字节。尚不能定位发生在 Get Text、App 参数传递或保存中的哪一段，不将本次现象推广到所有系统或输入方式。未验 App 编辑器的 BOM 导入导出，不建议以该入口作为已经验证的 BOM 保留方案。需要保留文件前导 BOM 时，应另行检查最终文件，不能把文本动作视为原文件字节保真工具。

## 复验与本机证据

直接调用回归位于 `Tests/Regression/ShortcutsChecks.swift`。在基线 `40bae5d` 加本轮回归改动上运行 `python3 scripts/check-core.py --opencc-path <锁定 SwiftyOpenCC> --defaults-path <锁定 SwiftyUserDefaults>`，退出 0；依赖分别为 `f5ba852` 与 `f66bcd0`。断言使用实际 `.perform()` 的返回值与独立字面量，未用编辑器转换结果作 oracle。原有四预设、10 MiB 边界及取消后新请求回归同时通过，没有新增 UI 自动化或全量 App 测试。

本次系统动作使用的是上述安装包身份；当前源码命令行回归不代表重新验过当前分发签名包，亦不以旧候选构建代替它。

本机原件在 `~/Library/Application Support/Codex/ui-evidence/OpenCCman/26-system-unicode-20261202/`：`input.raw`、`expected.raw`、`saved/`、`file-only/raw.txt`、`control/input.txt`、三份 actions plist、`convert-full-lifecycle.log`、`control-full-lifecycle.log`、`replace-full-lifecycle.log`、`replace-result.json`、`uppercase/`、`comparisons.json` 和 `core-bom.log`。早期筛选日志保留为历史过程，最终运行结论使用完整生命周期日志。未上传。

| 文件 | SHA-256 |
| --- | --- |
| `input.raw` 与两份无转换对照 | `416c2590be54adda91a21837794d3adaf501ed587a8611ff1467675560d2b5f0` |
| `expected.raw` | `cf0fba500ba4a337e8a4c25d1c2cf4e58a5359d6ac4ccd16f49aefc2a781da0d` |
| `saved/` 中转换结果 | `7f899db9c8d63829de1fc65547797acc399c558c1449ac5ad882641d06347659` |
| `uppercase/` 中 Replace Text 结果 | `522ebc2320d9f22e1ea54f2ff3f69bfeaf3a5dd643d4faad69eceea5dc7683ba` |

系统运行与当前源码直接调用属于不同构建层级，不以当前源码测试推断安装包内部参数。原四动作 QA 配置已按 plist 结构确认恢复，临时副本已收尾。本轮不关闭 #26；其他系统、真机、最低系统及分发构建未验证。另见[系统长稿保存对照](mac-system-output-20261202.md)。
