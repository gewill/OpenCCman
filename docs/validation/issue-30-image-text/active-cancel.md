# #30 识别任务执行后的取消与重开

2026-12-02，源码基线 `40bae5dc5cd2bba1d515f92c6bc340feb49411f4`，macOS 27.2.1（26B131），M4 Pro，Xcode 27.2（27B52，`/Applications/Xcode.app`）。本轮没有修改生产识别器、校对页或稿件模型，也没有发现新的产品缺陷。补充的证据分别覆盖生产识别服务与原生工作区，以下边界不合并推断。

## 生产识别服务：实际执行栈、取消与下一张图

[复验脚本](active-cancel/replay.py)将当前生产 `ImageTextRecognizer.swift` 与[独立探针](active-cancel/Probe.swift)编译到同一进程。[合成图生成器](active-cancel/Fixture.swift)只绘制固定文字，不读取照片、屏幕或个人资料。本机生成 PNG 为 6144 × 6144（NSImage 的 3072 点离屏画布使用本机 backing scale）；生产识别器仍将提供给 Vision 的长边限制在 3072 像素。图片不进入应用历史。

1. 不取消的对照先确认旧图能识别出 `OLD OCR CANCEL 73194628`，新图全文为五行 `NEW OCR REOPEN 85920731`。
2. 每个取消进程先发 ready，等待两秒给外部 `sample` 附加，再开始真实识别任务；探针在任务开始约 700 ms 后调用 `Task.cancel()`。同时采集三秒调用栈。
3. 只接受采样中同时存在 `VNImageRequestHandler.performRequests` 与 `VNRecognizeTextRequest.internalPerform`、旧任务在取消后以错误结束且没有返回旧文、进程正常退出的轮次。采样窗口结束之前不允许启动新识别，避免将新图的 Vision 栈冒充为旧图。
4. 随后让同一进程识别新图，全文必须与上述五行独立预期一致。

最终三轮均通过。生产识别器 UTF-8 文件 SHA-256 为 `a7a663a40c25017a8739f4c3a611b2ac1fbd39545fb734a5d160e1ead0f4df5e`。三轮均返回 `Swift.CancellationError`，没有返回旧文；新图均为 119 个 UTF-8 字节，与独立预期逐字节一致。前期多轮实验返回过 `com.apple.Vision` code 1，故不能把所有进行中取消都限定为 Swift 的 `CancellationError`；校对页按 `Task.isCancelled` 丢弃取消后的错误与结果。

```sh
# output 必须不存在；脚本只运行离屏图片生成与服务进程，不打开 App。
python3 docs/validation/issue-30-image-text/active-cancel/replay.py /absolute/path/to/new-evidence-directory
```

这是定向验收探针，不作为固定性能基准。700 ms 只是触发时机，不能单独证明 Vision 已开始；未捕获真实栈、取消太早或旧任务已经成功完成均会失败，不计作通过。前期解码阶段取消、零时长采样漏采及 350 ms 取消未捕获活动栈的尝试均未计入最终三轮。采样证明请求在本轮执行过；没有对取消调用的每一毫秒同步停栈。

## 原生 Mac 校对页与稿件状态

从同一基线构建双架构 Debug 2.4（30），复制为 `ActiveOCRCancelQA.app`，隔离 Bundle ID `org.gewill.OpenCCman.ActiveOCRCancelQA`，使用 Apple Development 签名，核对沙盒、用户选取文件读写权限及嵌套签名。仅测试进程传入 `-isPro YES`。本机 `build-identity.json` 记录主程序及 `OpenCCman.debug.dylib` 的 SHA-256；产品源码未改动。

- 先输入 `OLD WORKSPACE 73194628 头发和干杯。` 并转换，结果为 `OLD WORKSPACE 73194628 頭髮和乾杯。`。从系统文件选择器选取本轮合成旧图。
- 自然时序尝试中，一轮读到识别中后在后续调用取消，另一轮取树时已经识别完成。两者不计为精确的进行中取消证明。
- 受控轮仅对 QA PID `57120` 做有界调度对照：STOP 400 ms／CONT 40 ms，最多 25 秒，finally 发送 CONT。产品代码、Vision 请求及输入未替换。在同一 CUA 调用内，读到 `Recognizing text…`、Choose Image 和 Use as Source 禁用、Cancel 可用后点按 Cancel。点按前后两个时间戳相差 20 ms；读数与点按之间的间隔没有单独记录。校对页关闭，旧原文与旧结果完整保持。
- 独立采样 `gui-active-controlled/snapshot-128.txt` 在点按前约三秒捕获了该 QA 的 `ImageTextRecognizer.swift:28 → VNImageRequestHandler → VNRecognizeTextRequest.internalPerform`。它证明这轮真实 Vision 已执行，**不单独证明取消生效瞬间仍在该栈**；忙碌界面读数也不替代此项。此次没有获得原生取消瞬间的同步栈证据。
- 约 17 秒后重开校对页，初始为空；输入 `NEW REVIEW 85920731 é 👩🏽‍💻`（e 后为 U+0301），读回同一字符串。点 Use as Source 后原文一致，结果为空，Copy Result／Export TXT 禁用。没有看到旧识别文字回填。本轮没有证明旧工作尚未终止时立即重开这一更窄的竞争时序。

调度器已返回 0 并恢复 CONT，QA 已 Cmd-Q 退出。没有操作其他 App，也没有启动模拟器。

## 验证与证据

- 服务最终三轮及不取消对照：`replay-proof/report.json`、各轮 `active.sample.txt` 和事件日志。
- 现有 `bash scripts/check-image-text.sh` 通过：公开截图、空白／损坏文件、立即取消、镜像 HEIC 方向。它仍不等价于本轮新增的真实活动栈探针。
- Mac 双架构 Debug 构建成功；无生产代码变动，本轮未重建 iOS，也未运行全量测试或 UI 测试套件。`git diff --check` 通过。
- 本机证据目录：`~/Library/Application Support/Codex/ui-evidence/OpenCCman/30-active-recognition-cancel-20261202/`。包括上述服务报告、`gui-result.json`、`gui-observation.txt`、QA 签名／构建身份、调度事件及独立栈。前期未通过的观测（含顶层空的 `service-active.sample.txt`）保留原样，与最终 `replay-proof` 分开。

本轮不关闭 #30。不覆盖实体设备、最低系统、分发签名、离线冷模型或其他 OCR 质量／性能场景；也不以服务探针替代上述尚未获得的原生精确竞争时序证据。
