# 已写出首段时请求移除 iCloud 本机下载

2026-12-02，macOS 27.2.1（26B131）、Xcode 27.2（27B52），Apple Silicon。生产源码基线 `a6ba21cf89bc3ef8da209d8ee9f24ce0340935c2`，锁定 SwiftyOpenCC `f5ba852`；独立 Release 命令行程序直接编译实际生产服务，未修改生产逻辑，未启动 GUI。使用此前获准的同一份 [12 MiB 合成稿](icloud-placeholder-20261201.md)，没有新上传、账户／网络变更或其他云端文件操作。

## 身份与观察

开始前本地原件 SHA-256 为 `ffe8121483d51b45f5506add18552d8adbf8a0b768b4006b055279f82b9a551f`，整篇参考为 `d2c942e321b641a7fb95e8937e8b60c16dff607d4c25aaeb81e2bf1e2a081826`，均与历史记录一致。云文件为 12,582,908 字节，inode `375127109`，修改时间 `1796134181.091176986`，`isUbiquitousItem/isUploaded=true`、`isUploading=false`，初态 `NotDownloaded` 且带 `dataless`。先有界读回并核对原文，再开始转换。

| 时点（UTC） | 实际结果 |
| --- | --- |
| 13:12:37，生产下一次 `beforeRead` 暂停 | 已累计读取 262,144 字节，暂存实存 262,105 字节，逐字节等于参考的严格前缀；不是读前暂停。暂存 SHA-256 为 `81737f0bd8338b0d58178287ec5d8ab1b44e3604d4964b6eafe9f55c67d6ee96`。恢复目录有 1 条活动记录，`pending` 为 0；旧目标仍为哨兵。 |
| 独立进程请求 `evictUbiquitousItem` | 方法开始／错误返回 uptime 为 `292191.982937`／`292192.013506`，约 30.57 ms；进程退出 2，返回 `NSCocoaErrorDomain 255`，描述 “The file couldn’t be locked.”。未超时。包含进程启动的控制器观测约 45.05 ms。 |
| 返回后与 1 秒后，转换仍暂停 | 均为 `Current`、非 `dataless`，源 inode／大小／修改时间保持；旧目标哨兵和暂存正文保持。 |
| 独立守护进程放行 | 启动后约 1.08 秒因“请求观察完成”放行。转换钩子有 90 秒上限，驱逐进程 35 秒上限，守护进程至多 45 秒放行；控制进程等待不依赖被暂停的转换线程。 |
| 13:12:39，生产转换返回 | 成功读取／写出 12,582,908 字节，输出与完整参考逐字节一致；暂存目录已消失，恢复记录 0。读取源内容前先采样，仍为 `Current`、非 `dataless`。 |
| 随后再次正常转换 | 完整输出与同一参考逐字节一致；原文读回与本机备份逐字节一致。 |
| 13:12:40，所有描述符关闭后恢复 | 驱逐请求成功；再次核对为 `NotDownloaded`＋`dataless`，原 inode／大小／修改时间保持，已上传且未上传中，与初始现场一致。 |

哨兵 SHA-256 为 `7bccc48f3b3eef799e2e3d83b14d6e2e62c155fafbbaa4f423d6a931183a1bca`。目标和哨兵全在本轮新建的专用本机目录内。恢复记录只在任务活动期间存在；本轮没有错误遗留正文或待提醒记录。

**本轮只证实：活动转换时驱逐 API 返回锁错误，转换可继续完成。** 没有观察到真正失去本机数据，不能据此宣称“驱逐后原描述符仍可读”。没有额外打开观察描述符干扰提供方决策；完成输出证明的是原生产读句柄在未驱逐条件下继续可读。错误来自 API 返回，未定位其内部由 Foundation 还是 File Provider 哪一层产生。也不能据此宣称覆盖服务端下载失败、强制驱逐、第三方提供方或签名 App/UI。

## 最小复验工具与边界

[Probe.swift](icloud-active-eviction/Probe.swift) 将原工作线程与状态／驱逐包装整合为一个命令行入口；[replay.py](icloud-active-eviction/replay.py) 只处理操作者指定的一份同内容合成文件，以独立进程请求、放行及有界收尾。它不扫描云盘，不创建或上传云文件。输入必须已上传、初态为占位符；本地原件与参考摘要必须等于上表身份。不要把它用于真实稿件。输出目录必须尚不存在。

构建仅用系统 SDK 和与锁文件一致的本机 SwiftyOpenCC checkout。将下面三个变量设为独立目录／明确 checkout（`BUILD_DIR` 不存在）：

```sh
export REPO_ROOT="$PWD" BUILD_DIR="/path/to/new-local-build" OPENCC_CHECKOUT="/path/to/pinned/SwiftyOpenCC"
python3 - <<'PYBUILD'
import json
import os
import pathlib
import shutil
import subprocess

repo = pathlib.Path(os.environ['REPO_ROOT'])
build = pathlib.Path(os.environ['BUILD_DIR'])
dependency = pathlib.Path(os.environ['OPENCC_CHECKOUT'])
lockfile = repo / 'OpenCCman.xcodeproj/project.xcworkspace/xcshareddata/swiftpm/Package.resolved'
pins = json.loads(lockfile.read_text())['pins']
pin = next(pin for pin in pins if pin['identity'] == 'swiftyopencc')['state']['revision']
revision = subprocess.check_output(['git', '-C', str(dependency), 'rev-parse', 'HEAD'], text=True).strip()
status = subprocess.check_output(['git', '-C', str(dependency), 'status', '--porcelain'], text=True).strip()
if revision != pin or status:
    raise SystemExit('Use a clean checkout at the locked revision')
build.mkdir()
sources = build / 'Sources/Probe'
sources.mkdir(parents=True)
services = ['ChineseConversionService', 'TextFileService', 'StreamingTextFileService',
            'FileConversionRecovery', 'StreamingConversionPump', 'FileConversionPolicy']
for name in services:
    shutil.copy2(repo / 'OpenCCman/Services' / (name + '.swift'), sources / (name + '.swift'))
shutil.copy2(repo / 'docs/validation/issue-217-force-kill/icloud-active-eviction/Probe.swift',
             sources / 'Probe.swift')
manifest = '// swift-tools-version: 5.9\nimport PackageDescription\n'
manifest += 'let package=Package(name:"Probe",platforms:[.macOS(.v12)],dependencies:['
manifest += '.package(path:' + json.dumps(str(dependency)) + ')],targets:['
manifest += '.executableTarget(name:"Probe",dependencies:[.product(name:"OpenCC",package:"SwiftyOpenCC")])])\n'
(build / 'Package.swift').write_text(manifest)
subprocess.run(['swift', 'build', '-c', 'release', '--jobs', '2', '--package-path', str(build)], check=True)
PYBUILD
python3 docs/validation/issue-217-force-kill/icloud-active-eviction/replay.py   "$BUILD_DIR/.build/release/Probe" "/path/to/authorized/cloud-synthetic.txt"   "/path/to/local/original.txt" "/path/to/local/synthetic-oracle.txt" "/path/to/new-local-evidence"
```

运行构建目录里的产物，保留其 SwiftPM 资源包；不要只复制裸可执行文件。复验会下载指定原件以核身份，最后移除其本机下载并核对初始状态；不保证提供方下次仍返回相同错误。状态、请求开始／返回、暂停标记、读写字节、旧目标与暂存摘要、错误和收尾结果分别保存，不以请求成功代替实际驱逐。

### 维护者整改与本机对照

维护者抽查后，第二版移除了 Python 的全部 `assert` 门槛，改用显式校验与异常；循环、请求、放行、子进程收尾和现场恢复均展开为可读函数。源文件必须是已上传且不在上传中的普通占位文件，大小须为已知合成稿大小；本地原件与参考摘要匹配后，还要全文核对源内容，才允许请求驱逐。

首次全文核身只在启动 worker 前进行。首段暂停后的正式请求由 Swift 同一进程检查已接受的内容摘要令牌、源路径、设备号、inode、大小、纳秒修改时间和上传状态，并核对暂停 worker 的 PID、标记、期限和未放行状态；期间只查询元数据，不额外打开或全文读取源文件。`finally` 中恢复现场时，Swift 才单独重新核对完整原文和读取前后的身份，再请求驱逐，避免重复全文核验扰动活动转换。身份改变、核验失败、超时或暂停期限已过会撤销后续驱逐授权，记录无法确认恢复并非零退出；不会为了恢复初态而驱逐一个后来占用相同路径的文件。此时需保留报告后由操作者处理，不把未恢复计为通过。API 以 URL 为参数，这些检查不等同于对恶意并发路径替换提供按 inode 原子驱逐保证。

[checks.py](icloud-active-eviction/checks.py) 只用本机合成文件及 mock 请求计数：错大小、同大小错正文、首次核验及请求前元数据查询超时、已读后路径替换、同 inode 正文改变并恢复修改时间、放行期限已过、子进程超时、请求入口前更换身份、API 调用前读权限错误、已读后的元数据错误均未到达 mock 驱逐；未变源的正向对照到达一次 mock 驱逐；活动请求的全文读取计数不超过启动前的一次（暂停后新增读取为零）。普通 Python、`-O` 与 `PYTHONOPTIMIZE=1` 各 13 项均退出 0，所有真实云 API 调用为零。

```sh
python3 docs/validation/issue-217-force-kill/icloud-active-eviction/checks.py "$LOCAL_ORIGINAL" "$LOCAL_ORACLE"
python3 -O docs/validation/issue-217-force-kill/icloud-active-eviction/checks.py "$LOCAL_ORIGINAL" "$LOCAL_ORACLE"
PYTHONOPTIMIZE=1 python3 docs/validation/issue-217-force-kill/icloud-active-eviction/checks.py "$LOCAL_ORIGINAL" "$LOCAL_ORACLE"
```

Swift 探针在同一独立包中增量编译通过；本机原件的全文核身、正常／暂停放行转换输出一致，暂存和记录清零。实际本地非云文件及已替换路径在 Swift 驱逐入口被拒；`-O` 下的完整 Python 入口也拒绝本地文件且不调用驱逐入口。没有重跑实际 iCloud 试验；首段写出与锁错误等原始观察保持本页上半部的唯一一次边界。首轮便携草稿曾在暂停后重复全文核验，已按维护者要求删除；当前活动请求保持原实验“仅元数据采样、不额外读源正文”的条件，并多加接受令牌、PID／期限校验。第二轮结果见本机证据目录 `round2-checks-*.log`、`round2-swift-local-result.json` 和 `round2-validation-result.json`。

首次云端实验用单独的状态及驱逐包装，整合后的工具只在本机原件上补验（同目录增量重建，文档中的全新包构建步骤未另跑）：编译通过，状态／全文验证／正常转换／暂停放行通过，驱逐入口正确拒绝本地非云文件，无效初态不会触发收尾驱逐；没有为工具整合重复云端实验。首次实验的可执行文件未在后续重建前保存摘要，不用整合工具的二进制哈希代表首次实验产物；生产服务源码均与基线逐字节一致，原始控制器、日志及状态留在仓库外。该记录不提供签名 App 构建身份。

本机证据目录：`~/Library/Application Support/Codex/ui-evidence/OpenCCman/217-icloud-active-eviction-20261202/`，含首次 `report.json`、`worker-paused.jsonl`、请求与状态快照、暂停正文、独立放行记录，以及整合工具本机 smoke 日志。#217 保持开放。
