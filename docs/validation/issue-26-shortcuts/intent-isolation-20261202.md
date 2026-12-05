# 多 Intent 请求与存活工作区隔离

2026-12-02，在 `bbe58ea9` 加本轮测试改动上，使用项目现有 `scripts/check-core.py` 编译实际 App Intent、转换服务与 HomeViewModel，新增定向回归。没有修改业务实现，没有重复系统 UI 或增加大文件样本。

## 可证实的调度点

五个 Task 各自创建自己的 Intent 与输入，全部到达测试专用 actor 闸门后才继续。此时尚无请求进入 `perform()`；父任务只取消第五个 Task，然后放行全部请求。四个正常请求分别使用 Simplified、OpenCC Traditional、Taiwan、Hong Kong，使用短稿、不同前缀和独立字面量预期逐字节核对。第五个必须抛出 CancellationError，其他请求必须成功，随后另一个台湾预设请求必须返回自己的新结果。

闸门只控制测试调用方，不改变生产转换服务。测试证明多个同时存活请求的结果与取消状态互不污染；不承诺 C++ 同时执行、特定先后顺序、引擎运行中取消或系统 Shortcuts 的 Stop 时延。不用睡眠或“赶在转换结束前”的竞速判断取消。

## 工作区与额度

先以隔离 defaults 的临时 Pro 状态完成一次真实主页转换，得到非空结果及导出快照，然后恢复免费状态。Intent 执行期间主页次数已耗尽（12次）。存活工作区绑定不显示的 NSWindow，先用显式目标通知作正向路由对照。四类工作区路由通知另外用线程安全计数器观察，先逐项发出无负载通知证明观察器有效，再归零；请求后经过主队列屏障，必须没有路由通知。此过程不显示或操作 GUI。工作区使用独立稿件及文件名，记录原文、结果、导出快照、配置、原文件名和 sourceRevision。每个请求的结果被接收并完成通知屏障后，以及最后新请求完成后，都核对这些状态不变，且没有加载、错误或 Pro 弹窗状态，额度仍为12。耗尽额度下成功返回证明不被主页资格阻挡；计数保持12本身不能排除尝试预占额度，也不代表已覆盖低于上限时扣次。临时 Pro 只用于构造已有工作区结果，不用于执行 Intent。

这补充的是源码层真实 `.perform()` 调用，不能替代系统动作在真实免费账户额度耗尽时不显示购买页的端到端验收，也不验证 App 窗口创建行为。

## 复验与结果

macOS 27.2.1、Xcode 27.2；按锁定 revision 提供本地依赖：SwiftyOpenCC `f5ba852583e1fce34889da71f21a644359abe398`、SwiftyUserDefaults `f66bcd04088582c8fbb5cb8554d577e303bae396`。

```sh
python3 scripts/check-core.py --opencc-path /path/to/SwiftyOpenCC --defaults-path /path/to/SwiftyUserDefaults
```

实际退出0，新项输出 `PASS: five independently gated Intent requests`；入口中既有四预设、字节保真、10 MiB 与超限回归同时通过，没有额外新增容量循环。测试在随机独立 defaults 域运行，不改已安装 App 的设置。原始日志本机保存在 `~/Library/Application Support/Codex/ui-evidence/OpenCCman/26-intent-isolation-20261202/core-r2.log`，未上传。另完成相对链接与 `git diff --check`。

未验证：系统 Shortcuts 并发排程、系统转换中取消、最终分发包、移动真机、最低动作系统和三语界面。本记录不关闭 #26，也不将[已有系统停止实验](mac-system-stop-20261202.md)算成引擎中途取消成功。
