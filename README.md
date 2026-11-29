# V2盯盘 · iOS（GitHub 云端编译 + 自签安装）

无需 Mac、无需付费开发者账号：GitHub Actions 的 macOS 云端机器帮你编译出**未签名 IPA**，你在手机/电脑上用免费证书自签安装（7 天有效期，到期重签）。

## 功能

- **实时面板**：涨停/跌停/炸板/封板率/情绪温度/晋级率，三大指数，连板梯队，行业宽度，风向标盯盘，20 秒自动刷新
- **紧急警报**：踩踏结构、跌停失控、A 杀、温度骤降 → 本地通知推送（锁屏可见，每条当天只报一次）
- **手册V3 速查**：仓位闸门表、阶段识别、试错开合标准、失败剧本——盘面和策略在一个 App 里

## 第一步：把代码放到 GitHub（5 分钟）

1. 登录 github.com → 右上角 `+` → **New repository** → 名字填 `v2panel`（私有/公开都行）→ 不要勾选任何初始化文件 → Create
2. 上传本目录全部文件（保持目录结构：`.github/workflows/`、`Sources/`、`project.yml`、`README.md`）。网页端：仓库页 `uploading an existing file` 可拖拽，注意 `.github` 是隐藏目录，需先在本地压缩包上传或逐层建目录
3. 上传完成后点顶部 **Actions** 标签 → 左侧选「构建未签名IPA」→ **Run workflow**

> 有 Git 基础的话更省事：`git init && git add . && git commit -m init && git remote add origin <你的仓库地址> && git push -u origin main`

## 第二步：下载 IPA（约 5-10 分钟）

Actions 里点进运行中的任务，等待绿色 ✅（云端 macOS 首次编译约 5-10 分钟）→ 页面底部 **Artifacts** → 下载 `V2Panel-unsigned-ipa` → 解压得到 `V2Panel-unsigned.ipa`

## 第三步：自签安装（三选一）

**方式 A：Sideloadly（Windows/Mac 电脑 + 数据线，最简单）**
1. 电脑装 [Sideloadly](https://sideloadly.io/)，iPhone 用数据线连接
2. 拖入 IPA → 输入你的 Apple ID（免费的就行）→ Start
3. iPhone：设置 → 通用 → VPN与设备管理 → 信任开发者 → 打开 App
4. 7 天到期后连电脑重签一次

**方式 B：AltStore（Windows/Mac + 同一 Wi-Fi，可自动续签）**
1. 电脑装 AltServer（altstore.io），iPhone 装 AltStore
2. AltStore 里导入 IPA 安装；开启自动续签后只要手机和电脑同 Wi-Fi 就不会过期

**方式 C：爱思助手（Windows，全中文）**
1. 电脑装爱思助手 → 工具箱 → IPA 签名（Apple ID 免费签名）→ 签名后一键安装

## 常见问题

- **首次打开闪退/提示不受信任**：设置 → 通用 → VPN与设备管理 → 信任
- **iOS 16+ 需要开开发者模式**：设置 → 隐私与安全性 → 开发者模式
- **"无法验证 App"**：免费证书 7 天到期，重签即可
- **面板拉不到数据**：确认给了网络权限；App 直连东财/腾讯行情接口，无服务器
- **通知没弹**：首次打开会申请通知权限，要允许；App 需保持运行（前台/后台均可，别手动划掉）

## 重新编译

改了 `Sources/` 里的代码 → push 到 GitHub → Actions 自动重新编译 → 重新下载安装即可。

## 自定义风向标

改 `Sources/Core/EastmoneyService.swift` 顶部的 `WATCHLIST` 数组（腾讯代码格式：沪 `sh600715` / 深 `sz002148`），push 后自动重编译。
