# 选区预览、编辑原文与本地历史的连续验收

2026-12-02 至 12-03（台北时间），用同一个隔离 App 会话贯穿 #309 与 #28。未发现业务缺陷，本次只补验收记录。

## 来源与环境

- 干净源码 [81fa571](https://github.com/gewill/OpenCCman/commit/81fa5710835b006dc5b5d082c940d34d50b3065b)，Xcode 27.2（27B52），macOS 27.2.1。按 [CI 参数](../../CI.md) 构建 arm64 iOS Simulator Debug 2.4（30），只额外指定 `OPENCCMAN_BUNDLE_ID=org.gewill.OpenCCman.V24PreviewHistoryQA`，没有诊断补丁或预览专用编译入口。
- 本轮独占、沿用既有 QA 设备的 iPhone 17 模拟器，iOS 27.0，英文、默认字号，UDID `28AA700C-3A21-4661-8787-480505DC1393`。开始时为 Shutdown；本次仅安装新的隔离 Bundle，没有核对设备既有其他包。主程序 SHA-256 为 `ff10cf9a8f9a48f9a02f2d06e895d1651387298bfebc9f82906ac89ddcce183d`，实际 Debug 动态库为 `ef1916eece8a30dfc5171b9c4c0e26568e4097489c07391141951edd19031627`。
- AXe 2.1.1 实际触摸原生编辑器和屏幕键盘，读取控件与指定设备截图；仅在该模拟器复制结果。没有使用主机剪贴板或个人文稿。首次启动前只预置英文、非 Pro 与本版新功能已读状态，没有预置转换配置、稿件、额度或历史。首次转换出现系统评分提示后选择 Not Now，没有提交评分。

## 连续步骤与结果

原稿为内置示例：`鼠标里面的硅二极管坏了，导致光标分辨率降低。`。

| 步骤 | 实际读回 |
| --- | --- |
| 新装后 Try an example → Convert | 生成 s2t 全文；Copy Result、Export TXT 可操作。历史默认关闭，私有容器没有历史目录。 |
| 在原生编辑器将光标放到开头，调用系统 Select | 截图显示两个原生选区手柄，仅覆盖「鼠标」。打开 Compare Configurations，s2t 行为「鼠標」，s2twp 行为「滑鼠」。 |
| 选用 s2twp | 工作区显示 Taiwan · Standard + Idioms，完整原文保留，Copy 与 Export 仍可操作；选用后分页采集未读回旧结果全文，不据此声称逐字核对了该旧结果。 |
| 在保留的原选区通过屏幕键盘输入 Q，再收起键盘 | 原文变为 `Q里面的硅二极管坏了，导致光标分辨率降低。`，配置仍为台湾词组。旧结果改为待转换提示；截图中的 Copy／Export 图标灰显，AXe 不再列为可操作按钮。历史目录仍不存在。 |
| More → Conversion History → 开启 → Back → Convert | 显式转换完整新稿，结果为 `Q裡面的矽二極體壞了，導致游標解析度降低。`。Copy 与 Export 恢复可操作；Copy Result 读回 61 字节，与独立 s2twp oracle 相同。磁盘只有一条记录，原文、结果和 s → tw／Taiwan Idiom 配置完全对应此稿。 |
| 关闭历史，再回工作区，在「的」后用屏幕键盘插入 z 并 Convert | 原文为 `Q里面的z硅二极管坏了，导致光标分辨率降低。`，复制结果也与完整新稿的 s2twp oracle 相同；没有新记录，原档案字节保持。 |
| 再进历史 → Restore → 确认替换当前稿件 | 工作区恢复不含 z 的 61 字节原文与 61 字节结果，台湾词组配置和 Copy／Export 可操作状态均恢复。复制结果逐字节相同，历史仍关闭，档案未变；恢复前后读回的当日次数均为 2。 |

原稿的首次转换发生在午夜前；两次编辑后的手动转换在午夜后，当日次数分别为 1、2。不能把跨日计数当成预览或恢复扣次的证据；本轮确认恢复前后同日计数不变，预览免费及耗尽场景沿用[既有专项](exhausted-quota-20261202.md)。偏好文件有异步落盘延迟，不把紧邻动作的旧偏好当作即时界面状态。

记录中的原文与结果均按 UTF-8 存储。该单条档案为 364 字节，选用后编辑的新稿记录、关闭后的转换及恢复后档案 SHA-256 均为 `16f842beb87df7d2a492247ed9eaf91626f9f6b44a5a5b3d4750962c13a2c1f5`。恢复结果 SHA-256 为 `ebf3507135a0286621d7c23128bbaf6dfd3554e59bce2c42131342d3738fccfa`。

## 复核与边界

用上述三份全文和选区「鼠标」，分别运行 `printf %s '<原文>' | opencc --include-tofu-risk-dictionaries -c s2twp` 生成参考；本轮使用 OpenCC 1.4.2。核对 Copy Result 取回的字节，并解码隔离容器内 `ConversionHistory/history-v1.plist` 的 `sourceBytes`、`resultBytes` 与配置。不要只比较预览片段，也不要把旧结果当作新配置输出。

本机原件位于 `~/Library/Application Support/Codex/ui-evidence/OpenCCman/v24-preview-history-20261202/`。`identity.json`、`build.log` 记录构建；`selection-final.png` 与 `preview-scrolled.json` 记录原生选区和片段输出；`applied-ready.json`、`edited-cleared.png`、`keyboard-hide.json` 记录编辑前后控件；`disk-*.json`、`history-v1.plist`、三份 `*-result.actual` 和 `verify.py` 可独立重跑字节及状态断言，结果见 `verification.json`。

本轮只验证 Export TXT 的工作区可用／不可用状态，没有打开系统导出界面或写出文件。没有重测全部 16 行、容量／到期边界、错误重试、其他语言字号、Mac 界面、真机、最低系统、分发签名包或 VoiceOver。没有录屏，截图及控件读回不提供逐帧时序。模拟器内仅留下本次合成复制文本；空输入 `simctl pbcopy` 没有清空它，不声称已恢复剪贴板。隔离 App 已卸载，指定设备已确认 Shutdown，其他设备未动。
