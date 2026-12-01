# iPhone 关闭旧稿预览后打开新稿

2026-12-02，在 iPhone 16 模拟器（iOS 18.6，22G86）上，从文件选择器依次导入两份 UTF-8 稿件。旧稿正在预览时点 Done，新稿打开预览后才放行旧计算。旧任务收到取消，仅新稿发布了结果。滚动过程中逐屏读出的 16 项结果均与 OpenCC 1.4.2 单配置输出逐字节一致。

## 怎样复验

1. 使用源码 `96e6e48a38f1ea7b0e5e78879964b261fd6864b8`，在隔离检出中应用与 [Mac 实测](mac-dismiss-20261202.md) 相同的[等待与日志补丁](mac-dismiss-probe.patch)。本轮使用 Xcode 27.2（27B52）编译 arm64 iOS Simulator Debug 包，版本 2.4（30），Bundle ID 为 `org.gewill.OpenCCman.Preview309DismissMobile`。以 `simctl launch --stderr=<日志路径>` 启动，保留标准错误输出。
2. 将 `A309 旧稿 鼠标` 和 `B309 新稿 软件` 各存为一份无末尾换行的 TXT。导入 A 并打开 Compare Configurations，等到 `GATE_ENTER` 出现。此时信号文件尚不存在。点 Done，核实原文仍为 A，再导入 B。打开 B 的预览，等日志出现 `UI_START B309`。
3. 核对 `GATE_ENTER` 指向当前 QA 包数据容器的 `tmp/release-preview-309`，创建该空文件。滚动 B 的预览至底部，逐屏读出每项配置的标识和正文。最后点 Done。再次试验前清除本轮创建的信号文件或使用新的 QA 数据容器。

## 实际观察

同一 App 进程依次记录以下事件。第二行省略模拟器临时目录的绝对路径。

```text
QA309 UI_START A309
QA309 GATE_ENTER
QA309 UI_START B309
QA309 GATE_EXIT release cancelled=true
QA309 UI_CANCEL A309
QA309 UI_ROWS B309 16
```

用 `printf '%s' 'B309 新稿 软件' | opencc --include-tofu-risk-dictionaries -c <配置>.json` 对照每一项。表中按正文相同的配置合并展示。

| 预览正文 | 配置 | 数量 |
| --- | --- | ---: |
| B309 新稿 軟件 | s2t、s2tw、s2hk、s2hkp | 4 |
| B309 新稿 軟體 | s2twp | 1 |
| B309 新稿 软件 | t2s、tw2s、hk2s、tw2sp、hk2sp、t2tw、tw2t、t2hk、hk2t、t2jp、jp2t | 11 |

关闭 B 的预览后，原文框仍显示 `B309 新稿 软件`，主页结果显示待转换占位文案。截图与 AXe 读数覆盖英文、默认字号及 Done 按钮关闭。交互式下拉关闭、iPad、真机、分发签名包和逐帧显示均未在本轮验证。等待信号用于控制任务顺序，不能据此计算自然竞态的发生率或取消延迟。

本地证据目录为 `~/Library/Application Support/Codex/ui-evidence/OpenCCman/309-iphone-dismiss-20261202/`。`app.stderr` 保存事件原文，`18-b-rows.json` 至 `26-b-bottom.json` 保存滚动期间取得的界面读数，`28-return.json` 保存最终工作区状态。在该目录运行 `python3 verify.py` 可用本机 OpenCC 1.4.2 重新核对顺序、16 项结果及返回状态。
