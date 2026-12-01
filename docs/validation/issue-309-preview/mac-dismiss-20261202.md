# Mac 关闭进行中的预览后换稿

2026-12-02，在 macOS 27.2.1（26B131）、Xcode 27.2（27B52）上实测英文 Mac 工作区。以 `5db12b9` 为基线，加上[本次诊断补丁](mac-dismiss-probe.patch)，构建 arm64 Debug 2.4（30），使用独立标识 `org.gewill.OpenCCman.Preview309Dismiss` 和本地 ad hoc 签名。

## 怎样让两份稿件的预览重叠

正常预览在本机很快结束。补丁让 A 稿在第一个配置完成后等待本机文件信号，并向标准错误输出请求与结果标记。工作区、弹层、Done、取消检查和 16 项转换都走应用原有路径。补丁仅用于复验，并未编入正式应用。

1. 在上述基线的独立 QA 检出中用 `git apply --check docs/validation/issue-309-preview/mac-dismiss-probe.patch` 核对补丁（从包含本记录的提交取补丁）；再应用它。按 [CI 构建说明](../../CI.md) 构建原生 Mac Debug 包，另设上述 QA 标识。启动时保存标准错误，例如 `open -n --stderr "$qa_log" "$qa_app"`。
2. 在原文输入 `A309 旧稿 鼠标`，打开 Compare Configurations。首次运行时确认日志出现 `QA309 GATE_ENTER`，其指向的临时信号文件尚不存在。此时弹层显示等待指示器。点 Done 回到工作区，将整篇原文替换为 `B309 新稿 软件`，再打开预览。
3. 新弹层仍在等待，日志出现 `QA309 UI_START B309` 后，在日志给出的路径创建空文件，放行 A。记录中应出现 `GATE_EXIT release`；超过十分钟会自动放行并记录 `timeout`，不能计为本用例通过。下一轮运行前移除本轮创建的空文件。
4. 读取可滚动列表中的配置、输出与工作区最终状态。可用 `printf %s 'B309 新稿 软件' | opencc --include-tofu-risk-dictionaries -c s2twp` 对照台湾词组行，替换配置名称可对照其他行。

## 观察结果

两轮都使用同一个 QA 进程。第一轮由 `A309 鼠标` 换为 `B309 软件`，第二轮使用上述带「旧稿／新稿」的文本。每轮都先看见 A 弹层的等待指示器，点 Done 返回，再看见 B 弹层的等待指示器。两轮记录均依次为：

```text
QA309 UI_START A309
QA309 GATE_ENTER <本轮信号文件>
QA309 UI_START B309
QA309 GATE_EXIT release cancelled=true
QA309 UI_CANCEL A309
QA309 UI_ROWS B309 16
```

两轮均没有 `UI_ROWS A309`。第二轮滚动新弹层，从顶部和底部控件树按配置去重，读到 16 项，均含 `B309 新稿`。各行与 OpenCC 1.4.2 单配置命令的 UTF-8 输出逐字节一致，例如 `s2t` 为「B309 新稿 軟件」，`s2twp` 为「B309 新稿 軟體」。关闭新弹层后，原文仍为「B309 新稿 软件」，结果框为空，Copy Result 处于禁用状态。

本机证据位于 `~/Library/Application Support/Codex/ui-evidence/OpenCCman/309-mac-dismiss-20261202/`。其中 `app.stderr` 为运行日志，`ui-rows.json` 是第二轮界面读数整理，`identity.txt` 记录构建身份。实验控制了等待时点，未测自然竞态的发生频率、逐帧显示、移动端关闭预览或分发签名包。
