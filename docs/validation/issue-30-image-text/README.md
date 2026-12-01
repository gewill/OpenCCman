# #30 图片识别基线

2026-12-01，在 MacBook Pro（M4 Pro、macOS 27.2.1）上用 Release 优化的命令行程序运行 Apple Vision。源码基线为 `dc62440` 加本目录探针。样本来自项目已有的 [2.0 商店截图和原文说明](../../release/store-assets-2.0-20260926/README.md)，三张图片均为 1320 × 2868。没有读取相册或个人图片。

在仓库根目录运行以下命令。计时范围为单次 Vision 请求，包含识别与图像读取。峰值内存来自整个进程。

```bash
dir=$(mktemp -d)
swiftc -O docs/validation/issue-30-image-text/Probe.swift -o "$dir/probe"
/usr/bin/time -l "$dir/probe" docs/release/store-assets-2.0-20260926/ios/{zh-Hans,zh-Hant,en-US}/01-workspace.png
/usr/bin/time -l "$dir/probe" docs/release/store-assets-2.0-20260926/ios/{en-US,zh-Hant,zh-Hans}/01-workspace.png
```

对照文本来自项目发布样本，简体为「鼠标里面的硅二极管坏了，导致光标分辨率降低。」，繁体为「鼠標裏面的硅二極管壞了，導致光標分辨率降低。」。每段 22 字符，包含标点。英语界面将末尾的「低。」折到下一行，逐字比较时先拼接这两行。下表只统计两个编辑框，对整页操作按钮和图标没有质量评分。

| 界面语言 | 简体原文与样本差异 | 繁体结果与样本差异 | 首次顺序耗时 | 倒序第二次耗时 |
| --- | --- | --- | --- | --- |
| zh-Hans | 完全一致 | 裏读成裹 | 15.24 秒 | 0.16 秒 |
| zh-Hant | 漏「的」 | 裏读成裹，漏「的」 | 0.17 秒 | 0.18 秒 |
| en-US | 完全一致 | 裏读成襄，的读成钓 | 0.17 秒 | 0.37 秒 |

两次独立进程的峰值 RSS 分别为 150.25 MiB 和 128.09 MiB。第一次调用明显慢，具体原因未定位。系统识别之前是否已有模型缓存、断网首次调用、最低支持系统、iPhone 和 iPad 的质量与内存均未验证。

用 `sandbox-exec -p '(version 1)(allow default)(deny network*)'` 限制探针进程的网络后重跑三张图，识别文本与第一次逐行相同。系统服务的网络与初次模型准备未隔离。

据这组结果，取字应先展示可编辑的识别文本，由用户核对后再送入原文面板。识别和确认期间保留当前稿件；取消、无文字和图片读取失败均应回到原稿。转换继续使用当前工作区配置。以上是待实现与验收的交互，当前探针只覆盖本机对已有图片的识别。
