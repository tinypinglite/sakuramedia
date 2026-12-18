<p align="center">
  <img src="./wiki/public/brand/sakuramedia-logo.png" alt="SakuraMedia logo" width="88" />
</p>
<h1 align="center">SakuraMedia</h1>

<p align="center">
  <strong>自建 JAV / NSFW 私人影库工作台：把本地硬盘与 115 / 光鸭网盘里的影片，变成可刮削、可追更、可按画面跳看的多端影库。</strong>
</p>
<p align="center">
  Docker 后端 + Windows / macOS / Linux / Android / iOS 五端原生客户端 · 内置多源刮削、时间轴切片与以图搜画面 · 支持导出 STRM 接入 Emby / Jellyfin / Infuse
</p>

<p align="center">
  <a href="https://tinypinglite.github.io/sakuramedia/demo/?lang=zh"><strong>在线交互体验 (Demo)</strong></a>
  ·
  <a href="https://github.com/tinypinglite/sakuramedia/releases/latest"><strong>下载客户端</strong></a>
  ·
  <a href="https://tinypinglite.github.io/sakuramedia/zh-CN/guide/quick-start"><strong>10 分钟部署后端</strong></a>
  ·
  <a href="https://tinypinglite.github.io/sakuramedia/zh-CN/"><strong>阅读完整 Wiki</strong></a>
  ·
  <a href="https://tinypinglite.github.io/sakuramedia/videos/sakuramedia-demo.mp4"><strong>看 45 秒演示</strong></a>
</p>

<p align="center">
  <a href="https://github.com/tinypinglite/sakuramedia/stargazers"><img src="https://img.shields.io/github/stars/tinypinglite/sakuramedia?style=flat-square" alt="GitHub stars" /></a>
  <a href="./LICENSE"><img src="https://img.shields.io/badge/license-PolyForm%20Noncommercial%201.0.0-blue?style=flat-square" alt="License" /></a>
</p>

<p align="center">
  <sub><strong>简体中文</strong> · <a href="./README.en.md">English</a></sub>
</p>

<p align="center">
  <img src="./wiki/public/images/readme/home-hero.jpg" alt="SakuraMedia 桌面端与移动端界面预览" width="1100" />
</p>

<p align="center">
  原片可以有来有去，真正打动过你的时刻与片段应该留下来。<br />
  <a href="https://tinypinglite.github.io/sakuramedia/zh-CN/guide/collection-strategy"><strong>为什么做 SakuraMedia →</strong></a>
  ·
  <a href="https://tinypinglite.github.io/sakuramedia/zh-CN/guide/zero-migration-existing-library"><strong>存量片库零迁移接入 →</strong></a>
  ·
  <a href="https://tinypinglite.github.io/sakuramedia/zh-CN/guide/coexist-with-emby-jellyfin"><strong>与 Emby / Jellyfin / 飞牛共存 →</strong></a>
</p>

## 为什么选择 SakuraMedia

从找片追更、自动入库，到时间轴选段观影与长期收藏，一套自建服务覆盖完整闭环：

### 1. 看画面挑着看，留下真正喜欢的瞬间

- 🎬 **缩略图时间轴与快捷打标**：播放器右侧直接按时间铺开全片关键帧，点哪张就跳哪一秒；播放中按 `B` 秒标心动「时刻」，按 `,` / `.` 逐帧定位，支持多段视频合并连播、分轨异常兼容、外挂字幕、倍速、DLNA 局域网投屏与外部播放器（含 VR 影片唤起专用播放器）。
- ❤️ **三层收藏与「孤儿时刻」保护**：用手动片单与动态聚片的 **「智能片单」** 管整片，用 **时刻** 记秒数，用圈选区间生成的独立 MP4 **切片** 永久留存精华段落。**即便删掉几十 GB 原片腾空间，时刻依然作为孤儿时刻保留截图与合集关系，日后重下同番号媒体自动认领接回。**
- 🖼️ **以图搜画面 & 一句话搜镜头**：可选离线部署本地视觉模型（`MobileCLIP` / `SigLIP2` / `JoyTag`，按硬件自由选型）+ Qdrant，播放时按 `S` 键截取当前帧，或配合 `SigLIP2` 直接输入自然语言描述，跨全库缩略图、剧情图与封面秒搜相似场景并直跳对应时间点。

### 2. 轻松找片追更，多源刮削与自动下载入库

- 🔍 **多源并发刮削、手动补缺与内置翻译**：内置 9 款元数据源（含本地毫秒级查询的 **R18.dev 离线集**、JavBus、JavLibrary、DMM、AVMOO、JAV321 及 FC2 三源），按番号自动路由并发拼接并支持 6 槽位字段优先源、影片详情「单源手动刮削」逐字段对比，以及内置 OpenAI 兼容标题与简介翻译；内置「精选 | 漫游 | 榜单」发现中心，订阅女优只同步新作目录，绝不盲目全量下载。
- 🎯 **可视化选种策略与实时试跑**：在「系统设置 → 选种策略」自定义体积区间、最低做种数、必含/排除词与偏好词组优先级，输入任意番号即可**免保存实时试跑预览**命中种子；后台自动推送给本地 qBittorrent 或 115 / 光鸭离线下载，完成后自动入库。
- 📦 **双模式媒体库：托管入库 & 只读扫描**：通过统一「存储连接」建库——**托管媒体库**支持同盘硬链接秒级导入与自动追片整理，按规则自动打上 `4K`、`中字` 等媒体文件标签；已有整理好目录与 NFO 时，可直接建 **只读扫描媒体库** 原地定时扫描（附「未匹配」人工闭环，删记录绝不删原文件）。

### 3. 本地硬盘与云盘混搭，开放联动不锁死

- ☁️ **三套存储开箱内置与无损换仓**：官方镜像开箱内置 **本地存储与 qBittorrent**、**115 网盘** 与 **光鸭云盘**，同一网盘「存储连接」可被多个托管/扫描库共享不互踢。本地托管库硬盘满了可通过 **115 秒传批量迁往云端托管库**，媒体 ID、观看进度、缩略图与时刻全部无损继承。
- 📺 **PornBox 普通视频空间**：无番号的个人收藏、录屏或短片独立归入 PornBox，按合集自由排序；连播时右侧自动把多集关键帧拼成一条跨视频连续时间轴。
- 🔗 **STRM 导出与连接 AI Agent**：支持增量导出带独立只读签名的 `.strm` + `movie.nfo` 接入 **Emby / Jellyfin / 飞牛影视 / Kodi / Infuse**；也支持在设置里一键生成连接指令，把补片与技能开发能力授权给 Claude Code / Codex 等 AI Agent。

---

## 界面实拍

> 演示界面采用无版权实拍摄影素材与虚构番号数据。

<p align="center">
  <img src="./wiki/public/images/readme/carousel.gif" alt="SakuraMedia 界面轮播" width="900" />
</p>
<p align="center">
  <sub>系统概览 / 发现与漫游 / 影片详情 / 缩略图时间轴 / 独立切片 / PornBox 跨集连播</sub>
</p>

<p align="center">
  <a href="https://tinypinglite.github.io/sakuramedia/videos/sakuramedia-demo.mp4"><strong>▶ 观看 45 秒完整演示视频</strong></a>
</p>

<details>
<summary><strong>展开查看更多高清界面截图</strong></summary>

<p align="center">
  <img src="./wiki/public/images/readme/desktop-overview.png" alt="系统概览" width="1100" />
</p>
<p align="center">
  <sub>系统概览：媒体资产、实时工作队列与组件诊断、观看趋势、存储分布</sub>
</p>

<p align="center">
  <img src="./wiki/public/images/readme/desktop-discover.png" alt="发现中心" width="49%" />
  <img src="./wiki/public/images/readme/desktop-detail.png" alt="影片详情" width="49%" />
</p>
<p align="center">
  <sub>发现中心（精选 / 漫游 / 榜单） · 影片详情（演职员 / 剧照 / 时刻 / 多版本媒体）</sub>
</p>

<p align="center">
  <img src="./wiki/public/images/readme/desktop-mine.png" alt="我的主页" width="49%" />
  <img src="./wiki/public/images/readme/desktop-roam.png" alt="漫游片库" width="49%" />
</p>
<p align="center">
  <sub>「我的」个人中心（继续观看 / 最近入库 / 最近订阅） · 「发现 · 漫游」多维混排唤醒沉睡片库</sub>
</p>

<p align="center">
  <img src="./wiki/public/images/readme/desktop-player.png" alt="播放器与缩略图时间轴" width="1100" />
</p>
<p align="center">
  <sub>播放器与右侧关键帧时间轴：点击任意画面直达对应秒数，底栏一键添加时刻或搜当前画面</sub>
</p>

<p align="center">
  <img src="./wiki/public/images/readme/thumbnail-menu.png" alt="缩略图右键菜单" width="1100" />
</p>
<p align="center">
  <sub>缩略图右键菜单：相似图片、保存到本地、添加标记、立即跳转播放</sub>
</p>

<p align="center">
  <img src="./wiki/public/images/readme/thumbnail-timeline.gif" alt="缩略图时间轴滚动演示" width="400" />
  <img src="./wiki/public/images/readme/clip-selection.png" alt="圈选切片区间" width="400" />
</p>
<p align="center">
  <sub>时间轴自由浏览 / 圈选起止帧生成独立 MP4 切片</sub>
</p>

<p align="center">
  <img src="./wiki/public/images/readme/clips-page.png" alt="切片与切片合集" width="1100" />
</p>
<p align="center">
  <sub>切片页：独立小体积视频文件，支持归入合集无缝连播</sub>
</p>

<p align="center">
  <img src="./wiki/public/images/readme/pornbox-collection.png" alt="PornBox 视频合集" width="1100" />
</p>
<p align="center">
  <sub>PornBox 普通视频合集：手动编排顺序、一键播放全部</sub>
</p>

<p align="center">
  <img src="./wiki/public/images/readme/pornbox-timeline.png" alt="PornBox 合集连播时间轴" width="420" />
</p>
<p align="center">
  <sub>PornBox 合集连播：将多集视频关键帧拼成一条长卷，跨集跳转并随时标记时刻</sub>
</p>

<p align="center">
  <img src="./wiki/public/images/readme/desktop-image-search.png" alt="以图与文字搜画面" width="1100" />
</p>
<p align="center">
  <sub>以图搜图与文字搜画面：跨缩略图、剧情图与封面检索相似镜头</sub>
</p>

<p align="center">
  <img src="./wiki/public/images/readme/mobile-home.png" alt="移动端界面" width="260" />
</p>
<p align="center">
  <sub>移动端原生体验</sub>
</p>
</details>

---

## 存储与下载组合怎么选

不一定非要有大容量 NAS——只要有一台能长期跑 Docker 的迷你主机、软路由或 VPS，影片存本地还是存云盘完全由你决定：

| 方案组合 | 媒体存哪里 | 下载靠什么 | 适合谁 |
| --- | --- | --- | --- |
| 💾 **本地磁盘 + qBittorrent** *(官方镜像内置)* | 本地机械盘 / NAS 存储池 | qBittorrent | 有本地硬盘与 PT/BT 站点，追求同盘硬链接保种、NFO 只读扫描与局域网满速播放 |
| ☁️ **115 网盘 + 离线下载** *(官方镜像内置)* | 115 网盘 | 115 云端离线 | 本地不想挂大硬盘的小主机 / VPS 玩家，或想原地扫描云盘目录 / 将本地托管老片秒传迁云 |
| ☁️ **光鸭云盘 + 云添加** *(官方镜像内置)* | 光鸭云盘 | 光鸭磁力/种子云添加 | 轻量云存储、扫描挂载与 302 直链流媒体观影玩家 |

---

## 下载客户端与快速部署

> SakuraMedia 采用前后端分离架构：需要一台可运行 Docker 的主机部署后端，客户端连接你的后端使用，不能脱离后端单独运行。

1. **部署后端**：按 **[10 分钟部署与首片播放](https://tinypinglite.github.io/sakuramedia/zh-CN/guide/quick-start)** 启动 Docker Compose（官方镜像默认通过 `ghcr.io` 分发，同时提供 Docker Hub 镜像；开箱内置 14 款核心插件：本地 / 115 / 光鸭三套存储、9 款元数据源含 R18.dev 离线集与常用榜单）。
2. **安装客户端**：从 [GitHub Releases](https://github.com/tinypinglite/sakuramedia/releases/latest) 下载对应平台安装包连接后端即可使用：

| 平台 | 安装包 | 说明 |
| --- | --- | --- |
| **Windows** | `sakuramedia-windows-<版本>-setup-unsigned.exe` | 未商业签名；弹出 SmartScreen 时点「更多信息 → 仍要运行」 |
| **macOS (Apple Silicon)** | `sakuramedia-macos-<版本>-arm64.dmg` | 适用于 M 系列芯片；首次打开若提示未公证，在「隐私与安全性」中允许 |
| **macOS (Intel)** | `sakuramedia-macos-<版本>-x86_64.dmg` | 适用于 Intel 芯片 Mac；同上在「隐私与安全性」中允许 |
| **Linux (Beta)** | `sakuramedia-linux-<版本>-x86_64.flatpak` | 需已安装 Flatpak，执行 `flatpak install --user <文件>`；网盘库请用手动凭据登录 |
| **Android** | `sakuramedia-android-<版本>-release-signed.apk` | 直接安装 APK |
| **iOS** | `sakuramedia-ios-<版本>-sidestore-ready.ipa` | 需 iOS 15.0+，通过 SideStore / AltStore 或自签工具侧载 |

> **关于网页版**：官方后端镜像也在同一端口内置了网页版，但**不建议使用**——网页版未经测试，不保证任何功能可用性，请优先下载安装上方对应平台的原生客户端。

---

## 适合谁 / 不适合谁

- **非常适合你**：手头有 7×24 开机的 NAS（群晖、飞牛 fnOS、Unraid 等）、迷你主机或 Linux 服务器，希望用一套干净的现代软件打通刮削、追更、下载、时间轴看片与片段珍藏；既可以直接用自带五端客户端观看，也可以按需通过 STRM 导出桥接给家里的电视盒子。
- **不太适合你**：没有常开主机运行 Docker，或者期待“装个手机 App 打开就能免费在线看片”。**SakuraMedia 是纯粹的私有媒体库管理工具，本身不提供任何影片资源，也不内置任何盗版片源站点。**

---

## 社区、支持与参与贡献

- **排障第一步**：遇到刮削、下载或图搜异常，先在客户端 **「管理 → 系统概览」** 运行右上角的 **「组件诊断」**，并查阅 [Wiki 常见问题排查](https://tinypinglite.github.io/sakuramedia/zh-CN/faq)。你也可以下载离线 Wiki 包喂给 AI 助手帮你快速定位配置问题。
- **反馈 Bug 与建议**：前往 [GitHub Issues](https://github.com/tinypinglite/sakuramedia/issues)（请附上前后端与插件版本号、复现步骤及脱敏日志，**切勿上传任何违规截图、封面或隐私信息**）；日常交流欢迎来 [Discussions](https://github.com/tinypinglite/sakuramedia/discussions)。
- **参与共建**：点亮一颗 [Star ⭐](https://github.com/tinypinglite/sakuramedia/stargazers)、改进文档、提交客户端 PR，或参考 [插件开发指南](https://tinypinglite.github.io/sakuramedia/zh-CN/guide/plugin-development) 开发插件上架到 [sakuramedia-plugin-market](https://github.com/tinypinglite/sakuramedia-plugin-market)。本项目不接受捐赠，Star 与共建就是最好的支持。

## 风险与声明

- 本项目仅用于个人媒体管理与技术交流，不提供任何影片资源、种子或下载链接。
- 使用本软件产生的一切行为与后果由使用者自行承担，与开发者无关。
- 请在使用前了解并严格遵守所在地法律法规；如使用行为违反当地法律，请立即停止使用。
- 严禁将本软件用于任何商业用途。
- License: [PolyForm Noncommercial 1.0.0](./LICENSE)

<h2 align="center">Star History</h2>

<p align="center">
  <a href="https://github.com/tinypinglite/sakuramedia/stargazers">
    <picture>
      <source media="(prefers-color-scheme: dark)" srcset="https://tinypinglite.github.io/sakuramedia/star-history-dark.svg" />
      <source media="(prefers-color-scheme: light)" srcset="https://tinypinglite.github.io/sakuramedia/star-history-light.svg" />
      <img alt="Star History Chart" src="https://tinypinglite.github.io/sakuramedia/star-history-light.svg" />
    </picture>
  </a>
</p>
