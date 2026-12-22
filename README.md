# 车机遥控（iPhone 端）

给车机三块屏（前排中控 / 后排娱乐屏 / 仪表屏）做遥控的 iPhone App。iOS 17+ 无法用 TrollStore，采用 **GitHub Actions 云端编译 + 免费 Apple ID 自签** 的方式装到手机上，7 天重新签一次。

## 目录

- `Sources/` SwiftUI 源码
- `project.yml` XcodeGen 工程描述（云端用它生成 .xcodeproj）
- `.github/workflows/build-ipa.yml` 云端编译并产出 `CarRemote.ipa`
- `tools/build_ipa.ps1` 本地：触发云端编译并下载 ipa（需要 gh 已登录）

## 和车机 daemon 的接口约定

车机上跑一个 HTTP 服务（默认 8899），App 只认这些接口：

| 方法 | 路径 | 说明 |
|---|---|---|
| GET | `/ping` | 探活，返回 `{"ok":true,"screens":[{"id":0,"name":"前排中控","w":2560,"h":1440},{"id":2,"name":"后排娱乐屏","w":2560,"h":1440},{"id":3,"name":"仪表屏","w":1920,"h":720}]}` |
| POST | `/tap` | `{"d":0,"x":120,"y":340}` → `input -d <d> tap x y` |
| POST | `/swipe` | `{"d":0,"x1":..,"y1":..,"x2":..,"y2":..,"ms":200}` |
| POST | `/key` | `{"d":0,"code":4}` → `input keyevent`（4 返回 / 3 桌面 / 187 任务 / 24,25 音量 / 85 播放暂停） |
| GET | `/apps?d=0` | 返回 `{"apps":[{"pkg":"com.ss.android.ugc.aweme","label":"抖音"}]}` |
| POST | `/launch` | `{"d":0,"pkg":"..."}` → 在指定屏启动应用 |
| POST | `/home` | `{"d":0}` → 该屏回桌面 |
| GET | `/stream?d=0` | `multipart/x-mixed-replace` MJPEG，帧间隔约 100~200ms |

`d` 就是 Android 的 displayId：0 前排、2 后排、3 仪表。

## 编译（无需 Mac）

1. 仓库推到 GitHub（Actions 默认开着）。
2. 打 tag 或手动 Run workflow，`macos-14` runner 会执行 `xcodegen` + `xcodebuild`（`CODE_SIGNING_ALLOWED=NO`），产出未签名 `CarRemote.ipa`，作为 artifact 上传。
3. 下载 artifact 到 Windows：
   ```
   pwsh tools/build_ipa.ps1
   ```

## 签名安装（Windows + 免费 Apple ID）

两种工具任选其一：

- **Sideloadly**（推荐）：拖入 `CarRemote.ipa`，填 Apple ID，Start；首次装完到手机 `设置 → 通用 → VPN与设备管理` 信任证书。
- **爱思助手**（本机已装 D:\i4\i4Tools9）：`工具箱 → IPA 签名`，导入 ipa，用 Apple ID 登录签名后安装。

免费账号限制：7 天有效、最多 3 个 App、Bundle ID 固定（`com.doubao.carremote`）。

## 已知限制

- App 必须在前台才能保持画面；锁屏/切后台画面会断，重进自动重连。
- 局域网 HTTP 已在 Info.plist 打开 ATS 例外（`NSAllowsArbitraryLoads`），首次运行会弹“本地网络”权限，需允许。
- 手机和车机要在同一网段（车机热点或车内 WiFi）。
