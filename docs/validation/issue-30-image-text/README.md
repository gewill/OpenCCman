# #30 图片识别基线

[长截图整图取字与裁切对照](tall-screenshots.md)记录生产识别器的资源占用、两句中文的实际错漏和 iPhone 校对流程。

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

## 生产识别器在进程禁止联网时的表现

2026-12-02，在 M4 Pro、macOS 27.2.1（26B131）、Xcode 27.2（27B52）上，以 `swiftc -O` 将源码 `cda30a7` 的 [ImageTextRecognizer](../../../OpenCCman/Services/ImageTextRecognizer.swift) 与[连接探针](NetworkProbe.swift)编译为同一可执行文件。实验使用系统已有的 Vision 模型。三个样本均取自上述公开商店截图，每张追加不同的八位数字，先运行受限进程，再用同一图片启动允许联网的对照进程。

两个进程在调用生产识别器之前，都尝试连接测试脚本在 `127.0.0.1` 开设的临时 TCP 端口。受限组通过 `sandbox-exec` 禁止进程的网络操作，三次均返回 `EPERM`。对照组三次连接成功，监听端均接受了连接。套接字没有传输图片或正文。

| 图片语言 | 新增识别码 | 输出 UTF-8 字节数 | 两组全文比较 |
| --- | --- | ---: | --- |
| 简体中文 | 98344628 | 324 | 逐字节相同 |
| 繁体中文 | 82534933 | 322 | 逐字节相同 |
| 英语 | 70938170 | 323 | 逐字节相同 |

两个条件下都识别出当次数字和原截图中的「硅二极管」。固定种子重跑，三张输入和三份输出的 SHA-256 均复现。将受限组的规则改为允许联网做负对照，脚本检测到连接成功并报错退出。两组 OCR 都可能保留同样的错字，识别质量仍需按上文的人工样本文字核对。

[复验脚本](check-network.py)使用本机 Python 3、Xcode 命令行工具及 ImageMagick 7，本次 ImageMagick 为 7.1.2-34。参数指定一个空证据目录，可重放[本轮的种子、图片和结果摘要](network-results.json)。省略种子会生成新识别码。

```bash
output=$(mktemp -d)
python3 docs/validation/issue-30-image-text/check-network.py "$output" --seed 3739566066173730752
```

本机原始输出与连接日志位于 `~/Library/Application Support/Codex/ui-evidence/OpenCCman/30-ocr-network-denied-20261202/`。该实验验证了已有模型时生产 OCR 代码在受限进程中的表现。主机其他进程与系统服务仍可联网。整机断网、模型尚未安装时首次识别、iOS／iPadOS 设备与商店签名包的离线行为仍待实测。
