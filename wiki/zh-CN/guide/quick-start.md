---
outline: [2, 3]
description: "使用 Docker Compose 与 PostgreSQL 在 10 分钟内部署 SakuraMedia 后端，登录五端原生客户端，挂载或导入影片并立即起播。"
---

# 10 分钟部署与首片播放

这篇指南按**最短可用路径**设计：先用两个轻量容器（PostgreSQL + SakuraMedia 后端）把服务跑起来，导入你硬盘里已有的影片立刻开看。

跑通基础观影后，再按需选配下方的 **[自动下载与索引器](#可选一配置自动下载qbittorrent-索引器)**、**[中文字幕等插件市场扩展](/zh-CN/guide/plugins)** 或 **[以图搜图视觉向量服务](#optional-image-search)**。

## 准备客户端

客户端需要连接已部署的 SakuraMedia 后端才能使用，建议首次初始化先安装桌面端（配置媒体库、下载器与选种策略最顺手）。

前往 **[下载页](/zh-CN/download)** 获取 Windows、macOS（Apple Silicon / Intel）、Linux（Flatpak Beta）、Android 与 iOS 最新安装包及各平台首次运行放行说明。

---

## 阶段 1：Docker 部署后端

### 1. 规划宿主机目录

准备两个位置：**运行数据目录**（推荐放在 SSD）和**媒体父目录**（大容量机械盘/存储池）：

- **运行数据目录**（如 `./sakuramedia-data`）：存放数据库、配置、日志、缩略图缓存、切片与插件，不含原片视频。
- **媒体父目录**（假设为 `/mnt`）：为了让后续本地导入与 qBittorrent 下载都能享受**瞬间完成、不占双倍空间的同盘硬链接**，强烈建议把「已有影片目录」「SakuraMedia 正式媒体库目录」「下载器目录」放在**同一个挂载点下**：

```text
/mnt
├── av/          # 你手头已有的影片目录（示例名，按实际替换）
├── media/       # 新建空目录：交给 SakuraMedia 托管正式入库文件（请勿手动往里塞文件）
└── downloads/   # 可选：qBittorrent 下载保存目录
```

这样容器只需挂载一行 `- /mnt:/mnt`，三个目录就在同一文件系统内打通了。纯网盘用户（只用 115 / 光鸭）不挂本地媒体盘也可以运行。

### 2. 编写 `compose.yaml`

在打算存放 `sakuramedia-data` 的目录下新建 `compose.yaml`：

```yaml
services:
  postgres:
    image: postgres:16-alpine
    container_name: sakuramedia-postgres
    restart: unless-stopped
    environment:
      POSTGRES_DB: sakuramedia
      POSTGRES_USER: sakuramedia
      POSTGRES_PASSWORD: sakuramedia
    volumes:
      - ./sakuramedia-data/postgres:/var/lib/postgresql/data
    healthcheck:
      test: ["CMD-SHELL", "pg_isready -U sakuramedia -d sakuramedia"]
      interval: 10s
      timeout: 5s
      retries: 10

  sakuramedia:
    image: ghcr.io/tinypinglite/sakuramediabe:latest
    # 也可改用 Docker Hub 镜像：
    # image: tinyping/sakuramediabe:latest
    container_name: sakuramedia
    restart: unless-stopped
    depends_on:
      postgres:
        condition: service_healthy
    ports:
      - "38000:8000"   # 如端口冲突，修改左侧宿主机端口 38000
    environment:
      PUID: 0
      PGID: 0
      TZ: "Asia/Shanghai"
      # 若机器无法直连元数据站点或 GFriends，取消下方三行注释并改为你的局域网代理地址：
      # HTTP_PROXY: "http://192.168.1.2:7890"
      # HTTPS_PROXY: "http://192.168.1.2:7890"
      # NO_PROXY: "localhost,127.0.0.1,postgres,qdrant,siglip2-embed,joytag-embed,mobileclip-embed"
    volumes:
      - ./sakuramedia-data:/data
      # 改成宿主机上包含已有影片和目标媒体库的实际父目录（必须为绝对路径）：
      - /mnt:/mnt
```

::: warning 启动前核对三件事
1. 把 `- /mnt:/mnt` 左侧改成你宿主机真实的媒体盘路径（例如群晖常见为 `/volume1/video:/mnt`）。
2. 若修改了 `PUID` / `PGID` 以非 root 运行，请确保该 UID 对挂载的媒体目录拥有读写权限。
3. 内置的 9 款元数据插件（**R18.dev / JavBus / JavLibrary / DMM / AVMOO / JAV321 / FC2 / FC2CMADB / FC2DB**）需要容器能访问对应上游站点或镜像（如 `pics.dmm.co.jp`、`www.javbus.com`、`avmoo.shop`、`jp.jav321.com`、`api.video.dmm.co.jp` 等，完整域名见 FAQ；其中 **R18.dev** 会在首次启动时自动从 GitHub Release / 内置加速节点后台拉取约 80 MiB 离线 SQLite 数据集，拉取完成前自动跳过不阻塞其他源）。若配置容器 `HTTP_PROXY`，务必把内网服务 IP（如 qBittorrent、索引器）一并加进 `NO_PROXY`，避免内网流量误走代理；排障详见 [元数据网络与代理 FAQ](/zh-CN/faq#元数据插件网络与代理)。
:::

### 3. 启动并登录客户端

```bash
docker compose up -d
docker compose ps
```

等 `postgres` 显示 `healthy`、`sakuramedia` 显示 `running` 后，打开客户端填写服务器地址登录：

- **后端地址**：`http://你的服务器IP:38000`（右上角可先切换中/英文界面）
- **初始账号 / 密码**：`account` / `account`

::: warning 关于内置网页版
官方后端镜像也随同一端口（`http://你的服务器IP:38000`）内置了网页版，但**不建议使用**——网页版未经测试、不保证任何功能可用性，且受浏览器限制缺失部分解码与原生能力，请优先下载安装对应平台的原生客户端。
:::

登录后第一件事：进入侧边栏 **「管理 → 系统设置 → 账号安全」** 修改默认用户名与密码；再到 **「管理 → 系统概览」** 点击右上角组件诊断条的 **「开始检测」**，确认内置元数据源返回绿色通过。

---

## 阶段 2：建立存储连接、创建媒体库并导入第一批影片

官方镜像已预装并自动启用 **14 款核心插件**：**3 款存储 Provider**（本地存储与 qBittorrent、115 网盘、光鸭云盘）、**9 款元数据源**（R18.dev、JavBus、JavLibrary、DMM / FANZA、AVMOO、JAV321、FC2、FC2CMADB、FC2DB，首次安装默认将 R18.dev 置顶为首选离线源，并将 JavLibrary 绑定为互动数与评论来源）、**JavDB 排行榜**与 **更多影片榜单**，无需额外安装即可直接接入本地硬盘或 115 / 光鸭网盘并开始多源拼接刮削。

### 1. 确认或新增「存储连接」

首次部署会自动预置一条 **「本地存储」** 连接，纯本地硬盘用户可直接跳到下一步创建媒体库；如需接入 115 / 光鸭网盘，或想限定本地目录边界，可打开桌面端侧边栏 **「管理 → 系统设置 → 存储连接」** 新增或编辑（同一网盘账号在此完成一次登录即可被多个库共享）。

### 2. 创建媒体库（选择托管或扫描模式）

切到 **「管理 → 系统设置 → 媒体库」**，点击右上角 **「新增媒体库」**，选择刚刚建好的存储连接，按你的习惯任选一种模式：

- **方式 A：创建「托管媒体库」（推荐给配合自动追片下载的用户）**
  - **媒体库路径**：填 `/mnt/media`（影片正式入库后的托管目录，系统自动维护结构，勿手动改动内部文件）
  - **手动导入根目录**：填 `/mnt/av`（手工导入已有影片时允许浏览选择的源目录）
- **方式 B：创建「扫描媒体库」（适合已有整理好目录或 NFO、希望原地只读挂载的用户）**
  - 选择内容类型 **「JAV 影片」**（或「普通视频」），点 **「选择目录」** 加入 `/mnt/av` 等扫描目录，可勾选优先读取同目录 NFO 与本地封面，保存后即可在 **「浏览 → 媒体库」** 自动/立即扫描开看（不移动原文件、删库也不删文件；详见 [存储连接与扫描媒体库](/zh-CN/manual/media-libraries)）。

> 若后续需要配置 qBittorrent 自动下载，请务必至少创建一个 **托管媒体库**（下载器与「资源导入」仅支持写入托管库）。

### 3. 导入已有影片并播放（托管库路径）

1. 打开桌面端侧边栏 **「管理 → 媒体管理」**，切到最右侧的 **「资源导入」** 标签页（移动端位于左侧抽屉 **「资源导入」**）。
2. 选择 **「JAV 影片」→「新建导入」**，选中刚才创建的媒体库，在目录浏览器里勾选要导入的文件夹或视频文件（**首次强烈建议先选一个只有 2～3 部影片的小目录试跑**）。
3. 选择导入方式并点击 **「开始导入」**：

| 导入方式 | 行为说明 | 适用场景 |
|---|---|---|
| **保留源文件（推荐默认）** | 同挂载点优先**硬链接**（秒级完成、零额外空间、不影响做种）；跨盘自动回退为复制 | 绝大部分 NAS / PT 保种场景 |
| **导入成功后删除源文件** | 先复制进媒体库，校验入库成功后再删除源目录原件（等效移动） | 想把散乱下载目录整理进正式库并腾空间 |
| **原地导入** | 不硬链接也不复制，直接引用源文件当前路径；源文件路径变动会导致媒体失效 | 目录早已归档整齐、绝不再挪动文件 |

4. 到 **「管理 → 任务中心」** 查看实时导入进度。导入会自动从文件名识别番号并联网刮削封面、演员与剧照（识别不了的奇葩文件名可在失败条目里点「手动匹配」）。
5. 完成后点进影片详情，点击 **「播放」** 即可体验客户端解码与右侧缩略图时间轴（导入或扫库完成后后台会自动立即触发缩略图生成，同时每 30 分钟定时巡检补漏）。

---

## 可选一：配置自动下载（qBittorrent + 索引器）

想在发现页看到心仪新片点一下「订阅」就自动找种、下载并入库？只需补齐 **下载器** 和 **Torznab 索引器（Jackett / Prowlarr）** 两项配置：

### 1. 确保下载目录映射一致

假设你的 qBittorrent 容器把宿主机 `/mnt/downloads` 挂载成了容器内的 `/downloads`，而上面 `sakuramedia` 容器把宿主机 `/mnt` 挂载成了 `/mnt`——那么同一份下载文件在两边看到的路径分别是 `/downloads` 和 `/mnt/downloads`。

### 2. 添加下载器

进入 **「管理 → 系统设置 → 下载器」** 新增，目标媒体库选择刚才建好的本地库：

<Screenshot src="/images/guide/download-client-form.png" alt="添加 qBittorrent 下载器" caption="填写 qBittorrent WebUI 连接信息与容器内外的下载根目录映射，保存前先点「测试配置」。" />

- **qBittorrent 地址**：如 `http://192.168.1.10:8080`
- **用户名 / 密码**：qBittorrent WebUI 凭据
- **qBittorrent 保存根目录**：`/downloads`（qB 自己看到的下载根路径）
- **后端下载根目录**：`/mnt/downloads`（`sakuramedia` 容器看到的同一物理目录）

点击右下角 **「测试配置」**，确认连通性与硬链接检测通过后保存。

### 3. 添加索引器并绑定下载器

进入 **「管理 → 系统设置 → 索引器」** 新增：

- **资源地址**：粘贴 Jackett 某站点的 `Copy Torznab Feed` 完整链接，或 Prowlarr 索引器的 RSS/Torznab 完整地址（**不要填面板首页地址**）。
- **API Key**：Jackett 填右上角 API Key；Prowlarr 链接若已带 `?apikey=...` 可留空。
- **绑定下载器**：勾选刚创建的 qBittorrent 下载器（支持绑多个，排第一的作为默认下载器），点 **「测试连通性」** 通过后保存。

::: tip 精细控制下什么画质与字幕版本
默认选种策略会自动挑选 `1～40 GiB`、做种数 `≥ 1` 的资源。你可以随时到 **「系统设置 → 选种策略」** 自定义必含词（如中字、`4K`）、排除词与排序权重，并用任意番号实时预览命中结果——详见 [发现、订阅与自动下载](/zh-CN/manual/subscriptions#配置自动选种策略)。
:::

---

## 可选二：启用相似影片与以图搜图（Qdrant + 视觉向量模型） {#optional-image-search}

基础观影、缩略图时间轴、时刻与切片都**不需要**向量服务。只有当你希望使用**「用画面搜相似画面」「输入文字搜镜头」**或更高精度的视觉相似影片推荐时，再往 `compose.yaml` 追加 `qdrant` 与下方对应硬件的**一个**视觉向量容器即可。

### 硬件配置与模型选型建议

| 宿主机硬件平台 | 推荐镜像 | 支持能力 | 选型说明 |
| --- | --- | --- | --- |
| **无 NVIDIA 显卡（ARM / AMD / x86 纯 CPU）**<br>含树莓派、ARM NAS 及无 AVX/AVX2 老旧 x86 CPU | `tinyping/mobileclip-embed-service:cpu` | 仅以图搜图 | **无独显首选**：基于 JoyTag 蒸馏的轻量化 768 维模型，在纯 CPU 上即可获得可观的推理速度，默认单核推理，低功耗设备也能流畅运行 |
| **Intel 核显**（Gen9 及以上：HD 500/600、UHD、Iris Xe、N100/N150、Arc 等） | `tinyping/mobileclip-embed-service:intel` | 仅以图搜图 | OpenVINO 核显加速的轻量化模型，兼顾速度与低负载；12 代及以上核显追求更高以图搜图精度也可选 `tinyping/joytag-embed-service:intel` |
| **需要「文字搜画面」或保留现有方案** | `tinyping/siglip2-embed-service:{cpu,intel,cuda}` | 以图搜图 + 文字搜画面 | 唯一内置文本塔、支持自然语言文字搜画面的模型，可继续按宿主机硬件选用对应镜像 |
| **NVIDIA 独显** | `tinyping/joytag-embed-service:cuda` | 仅以图搜图 | CUDA 加速（如 RTX A2000 约 23 张/秒、峰值显存约 1.1 GB），448×448 高精度模型以图搜图效果最佳；如需「文字搜画面」可改用 `siglip2-embed-service:cuda` |

::: info 模型能力与资源说明
- **是否支持「文字搜画面 (`Tt`)」**：仅 **`SigLIP2`** 内置文本塔，支持自然语言文字搜画面；**`MobileCLIP`** 与 **`JoyTag`** 专注以图搜图，不支持文字搜图（发起文字搜图会返回 `503`）。
- **无 PyTorch、内置权重与空闲释放**：三款镜像均已内置模型权重与推理运行时（不需手动下载或挂载模型目录），且均支持空闲自动卸载推理子进程（默认 `IDLE_UNLOAD_SECONDS=300`，空闲常驻内存仅约 85–100 MB，CUDA 显存完全归零）。`MobileCLIP` 与 `JoyTag` 的 `:cpu` 镜像默认单核推理（`CPU_INFERENCE_THREADS=1`），避免拉满低配 NAS。
:::

::: code-group

```yaml [无 N 卡 / 通用 CPU (MobileCLIP CPU)]
  qdrant:
    image: qdrant/qdrant:v1.20.2
    container_name: qdrant
    restart: unless-stopped
    environment:
      QDRANT__SERVICE__HTTP_PORT: "6333"
      QDRANT__LOG_LEVEL: "INFO"
    volumes:
      - ./sakuramedia-data/image-search-index:/qdrant/storage
    ulimits:
      nofile:
        soft: 65536
        hard: 65536

  mobileclip-embed:
    image: tinyping/mobileclip-embed-service:cpu
    container_name: mobileclip-embed
    restart: unless-stopped
    environment:
      CPU_CONCURRENCY: "1"
      CPU_INFERENCE_THREADS: "1"   # 纯 CPU 默认单核推理，可按 CPU 核心数按需调大
      IDLE_UNLOAD_SECONDS: "300"
```

```yaml [Intel 核显 (MobileCLIP Intel)]
  qdrant:
    image: qdrant/qdrant:v1.20.2
    container_name: qdrant
    restart: unless-stopped
    environment:
      QDRANT__SERVICE__HTTP_PORT: "6333"
      QDRANT__LOG_LEVEL: "INFO"
    volumes:
      - ./sakuramedia-data/image-search-index:/qdrant/storage
    ulimits:
      nofile:
        soft: 65536
        hard: 65536

  mobileclip-embed:
    image: tinyping/mobileclip-embed-service:intel
    container_name: mobileclip-embed
    restart: unless-stopped
    devices:
      - /dev/dri:/dev/dri
    group_add:
      - "105"   # 先在宿主机执行 getent group render 查出实际 GID 替换此处数字
    environment:
      CPU_CONCURRENCY: "1"
      IDLE_UNLOAD_SECONDS: "300"
```

```yaml [文字搜图 / CPU (SigLIP2 CPU)]
  qdrant:
    image: qdrant/qdrant:v1.20.2
    container_name: qdrant
    restart: unless-stopped
    environment:
      QDRANT__SERVICE__HTTP_PORT: "6333"
      QDRANT__LOG_LEVEL: "INFO"
    volumes:
      - ./sakuramedia-data/image-search-index:/qdrant/storage
    ulimits:
      nofile:
        soft: 65536
        hard: 65536

  siglip2-embed:
    image: tinyping/siglip2-embed-service:cpu
    container_name: siglip2-embed
    restart: unless-stopped
    environment:
      CPU_CONCURRENCY: "1"
      MALLOC_TRIM_THRESHOLD_: "131072"
      # 内存紧张且不需要“文字搜画面”时可改为 "false"，仅加载图片塔省内存：
      TEXT_TOWER_ENABLED: "true"
```

```yaml [文字搜图 / Intel 核显 (SigLIP2 Intel)]
  qdrant:
    image: qdrant/qdrant:v1.20.2
    container_name: qdrant
    restart: unless-stopped
    environment:
      QDRANT__SERVICE__HTTP_PORT: "6333"
      QDRANT__LOG_LEVEL: "INFO"
    volumes:
      - ./sakuramedia-data/image-search-index:/qdrant/storage
    ulimits:
      nofile:
        soft: 65536
        hard: 65536

  siglip2-embed:
    image: tinyping/siglip2-embed-service:intel
    container_name: siglip2-embed
    restart: unless-stopped
    devices:
      - /dev/dri:/dev/dri
    group_add:
      - "105"   # 先在宿主机执行 getent group render 查出实际 GID 替换此处数字
    environment:
      CPU_CONCURRENCY: "1"
```

```yaml [NVIDIA 独显 (JoyTag CUDA)]
  qdrant:
    image: qdrant/qdrant:v1.20.2
    container_name: qdrant
    restart: unless-stopped
    environment:
      QDRANT__SERVICE__HTTP_PORT: "6333"
      QDRANT__LOG_LEVEL: "INFO"
    volumes:
      - ./sakuramedia-data/image-search-index:/qdrant/storage
    ulimits:
      nofile:
        soft: 65536
        hard: 65536

  joytag-embed:
    image: tinyping/joytag-embed-service:cuda
    container_name: joytag-embed
    restart: unless-stopped
    gpus: all   # 需宿主机已装好驱动与 nvidia-container-toolkit
    environment:
      CPU_CONCURRENCY: "1"
      IDLE_UNLOAD_SECONDS: "300"
```

:::

启动容器后，按下面两步启用：

1. 打开桌面端 **「管理 → 系统设置 → 高级设置」**，在「图搜 / 相似度」分组开启 **「相似影片与向量服务」** 与 **「图片与文字搜图」**：
   - 同 Compose 网络下，`Qdrant` 保持默认 `http://qdrant:6333`；嵌入服务地址按你部署的容器名填写 `http://mobileclip-embed:8080`、`http://siglip2-embed:8080`（默认）或 `http://joytag-embed:8080`（跨机器部署时映射端口并改为远端直连地址）。
2. 保存配置并执行 `docker compose restart sakuramedia` 生效。后台每 5 分钟自动将新增缩略图、剧照与封面编码入库。

::: warning 日后更换模型需要重建索引
`MobileCLIP`、`SigLIP2` 与 `JoyTag` 各自使用独立的向量空间，已有索引不可混用。如果你从旧模型切换到新模型，重启后端后前往 **「管理 → 系统设置 → 系统维护」** 点击 **「重建图搜索索引」**，系统会清空旧向量并自动重新编码。
:::

---

## 下一步阅读

- 了解内置 **14 款插件（含 115 / 光鸭、9 款元数据源与 R18.dev 离线集）**、多源拼接、内置标题简介翻译，或按需加装 **中文字幕 / 女优资料补全**：阅读 [插件生态与选配指南](/zh-CN/guide/plugins)
- 掌握日常找片、漫游、时间轴播放与智能整理：进入 [使用指南](/zh-CN/manual/)
