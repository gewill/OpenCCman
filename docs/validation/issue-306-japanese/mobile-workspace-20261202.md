# 日文新旧字形在 iPhone 和 iPad 工作区的转换与复制

2026-12-02，在 iPhone 16 和 iPad Pro 11 英寸（M4）模拟器上，各用两份独立 TXT 导入、转换并复制结果。两台设备的四份剪贴板文本都与 OpenCC 1.4.2 对应配置的输出逐字节相同，转换后原文框仍保留各自的输入。[Issue #306](https://github.com/gewill/OpenCCman/issues/306)

## 环境

- 两台模拟器均使用 18.6（22G86）系统、英文界面。主机为 macOS 27.2.1，工具链为 Xcode 27.2（27B52），使用 AXe 2.1.1 实际点按工作区控件。
- 两端安装同一份 arm64 iOS Simulator Debug 构建，版本为 2.4（30），独立 Bundle ID 为 `org.gewill.OpenCCman.Kanji306MobileQA`。构建使用干净的 [97bc3f8](https://github.com/gewill/OpenCCman/commit/97bc3f8e95017c0e3df62791b6acb6f072fd4494) 和工程锁定的包版本。

## 实测结果

| 方向 | 导入的原文 | 两台设备复制出的结果 | UTF-8 字节 |
| --- | --- | --- | ---: |
| 旧字体 → 新字体（`t2jp`） | `圖書館で舊字體を學ぶ。カナ ABC 42` | `図書館で旧字体を学ぶ。カナ ABC 42` | 46 |
| 新字体 → 旧字体（`jp2t`） | `学校で国語と芸術を学ぶ。テスト 42` | `學校で國語と藝術を學ぶ。テスト 42` | 48 |

## 复跑

在空目录里生成无 BOM、无末尾换行的两份测试稿，再用带日文字典的 OpenCC 1.4.2 命令行生成参考文件。

```bash
printf '%s' '圖書館で舊字體を學ぶ。カナ ABC 42' > QA306-A.txt
printf '%s' '学校で国語と芸術を学ぶ。テスト 42' > QA306-B.txt
opencc --include-tofu-risk-dictionaries -c t2jp.json < QA306-A.txt > t2jp.expected
opencc --include-tofu-risk-dictionaries -c jp2t.json < QA306-B.txt > jp2t.expected
```

1. 将两份 TXT 放入模拟器的「文件」。打开 OpenCCman 的转换设置，在 From 选 Japanese Kyūjitai，确认首页摘要的目标是 Japanese Shinjitai。用 Import TXT 选 A，点 Convert，再点 Copy Result。
2. 将下方命令中的 `UDID` 设为正在点验的模拟器，运行第一组 `pbpaste` 和 `cmp`。对照原文框、文件名和当前方向。
3. 在设置用 Swap 交换来源和目标，并通过 Import TXT 选 B。第二次转换前，核对首页显示 Japanese Shinjitai → Japanese Kyūjitai、原文是 B，旧结果的复制按钮已不可用。点 Convert 和 Copy Result，再运行第二组命令。每台模拟器各执行一遍。

```bash
xcrun simctl pbpaste "$UDID" > t2jp.actual
cmp t2jp.expected t2jp.actual

xcrun simctl pbpaste "$UDID" > jp2t.actual
cmp jp2t.expected jp2t.actual
```

本轮在 iPhone 上先导入 B 再确认交换，iPad 上先交换再导入 B。四次比对均通过。两个方向在两台设备各自生成的剪贴板 SHA-256 如下。

- `t2jp` 为 `5b91c4ec10937c2245352935d495b215b814c3d28e5ae5dbb10613202113bdbe`。
- `jp2t` 为 `e424dd918417a4e2409be12d65f166d324062ddc32fc2d6cd60ed526615266d4`。

原始控件记录、复制文本及复核脚本保存在本机 `~/Library/Application Support/Codex/ui-evidence/OpenCCman/306-mobile-workspace-20261202/`。两台模拟器已恢复关机。仓库的[配置与引擎回归用例](../../../Tests/Regression/FileChecks.swift)另行覆盖方向映射和词例。此次点验仅覆盖模拟器英文工作区。真机、最低系统、签名分发包及 VoiceOver 朗读未在本轮验证。
