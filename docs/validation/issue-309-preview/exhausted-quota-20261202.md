# 免费次数耗尽后仍可预览和选用配置

2026-12-02，在 Apple M4 Pro、macOS 27.2.1（26B131）、arm64 的 Mac 原生英文 GUI 中点验。使用干净源码 `40bae5dc5cd2bba1d515f92c6bc340feb49411f4`、Xcode 27.2（27B52）构建的 Debug 2.4（30），隔离标识 `org.gewill.OpenCCman.PreviewQuota309`。本轮不修改产品代码，不使用独立预览编译入口。build.log 记录 BUILD SUCCEEDED，主程序和实际 Debug 动态库摘要已重算核对。

| 构建身份 | SHA-256 |
| --- | --- |
| 主程序 | `0196983dae36e5cdc3dd6cc710490aa523956892134004a3145beee82b8cb26b` |
| Debug 动态库 | `9c1e49b670ff0cc5e709ec656dbd8ec352fef8806dd7e56fd022574504aaa72f` |

## 真实工作区与次数读回

隔离偏好预置 `isPro=false`、当日已使用 11 次、简体转 OpenCC 繁体（s2t）。只预置前 11 次，没有实际重复点击 11 次。随后由主任务实际操作 GUI，并以独立监控读取偏好；下表时间为 UTC。每个 UI 观察取最近的偏好样本，时间差为 0.001–0.236 秒，不代表同一原子快照。

原文为 `Q309 鼠标里面的软件和硅二极管。`。s2t 结果为 `Q309 鼠標裏面的軟件和硅二極管。`；s2twp 预览为 `Q309 滑鼠裡面的軟體和矽二極體。`，均与本轮 expected.json 相符。

| 时间 | 实际操作／界面 | 最近偏好样本 |
| --- | --- | --- |
| 06:54:49.008 | 原文已输入，结果为空；Convert 与 Compare Configurations 可用 | 11 次，s → t，Not convert |
| 06:55:02.035 | 点击主页 Convert，显示完整 s2t 结果 | 12 次，s → t，Not convert |
| 06:55:19.206 | 耗尽后打开预览，台湾词组行显示上述 s2twp 正文，按钮 Value 为 s2twp | 12 次，原配置保持 |
| 06:55:37.311 | 点击 Use This Configuration 返回；原文和此前 s2t 结果均保持 | 12 次，s → tw，Taiwan Idiom |
| 06:55:51.371 | 再点主页 Convert，出现 Pro only feature / Unlimited calculations，提供 Pro 与 Cancel | 12 次，台湾词组配置保持 |
| 06:56:06.722 | 点 Cancel；原文和旧 s2t 结果均保持 | 12 次，台湾词组配置保持 |
| 06:56:24.229 | 再开预览，同稿 s2twp 正文和选用按钮仍可见 | 12 次，台湾词组配置保持 |
| 06:56:39.599 | Done 返回，原文和旧 s2t 结果保持 | 12 次，台湾词组配置保持 |

所有监控样本的 isPro 均为 false。实际主页成功转换将次数从 11 增至 12；之后预览、选用、受限转换及取消均没有增加已用次数。选用配置没有把预览结果写回工作区，也没有冒充一次主页转换。拒绝转换后旧结果保持可见，不能把它解释为台湾词组配置的新输出。

## 结论与边界

本轮补齐[产品决定](../../OPENCC_ROADMAP.md)：所有用户可免费预览，预览及选用配置不计次，主页转换沿用既有计次规则。[核心回归](../../../Tests/Regression/CoreChecks.swift)另有同一业务边界的模型／服务断言；本记录是 GUI 与偏好读回，不以源码断言代替点验。

实际只验英文 Mac 工作区，没有验简体／繁体界面、iOS/iPadOS、真机、最低系统、分发签名包、VoiceOver、不同字号／缩放／窗口矩阵，也没有覆盖购买／恢复交易或账户验收。本轮只核对台湾词组一行，不重做 16 项输出矩阵或关闭换稿竞态。未录制视频或取得逐帧时序；GUI 观察和时间对齐偏好仅证明表中场景。#309 保持开放。

原始记录保存在本机证据目录 `ui-evidence/OpenCCman/309-exhausted-preview-20261202`：observations.tsv、preferences.jsonl、stages.json、expected.json、seed.plist、build.log、bundle.txt、source.txt、toolchain.txt 和 binary.sha256。个人绝对路径不纳入仓库。
