---
outline: [2, 3]
---

# 10 分钟部署与首片播放

这篇指南按**最短可用路径**设计：先用两个轻量容器（PostgreSQL + SakuraMedia 后端）把服务跑起来，导入你硬盘里已有的影片立刻开看。

跑通基础观影后，再按需选配下方的 **[自动下载与索引器](#可选一配置自动下载qbittorrent-索引器)**、**[115 / 光鸭网盘插件](/zh-CN/guide/plugins)** 或 **[以图搜图视觉向量服务](#optional-image-search)**。

## 准备客户端

客户端需要连接已部署的 SakuraMedia 后端才能使用。建议先从 [GitHub Releases](https://github.com/tinypinglite/sakuramedia/releases/latest) 下载桌面端安装包（首次配置在桌面端最顺手）：

| 平台 | 安装包名称 | 安装提示 |
|---|---|---|
| **Windows** | `sakuramedia-windows-<版本>-setup-unsigned.exe` | 未购买商业代码签名；弹出 SmartScreen 时点「更多信息 → 仍要运行」 |
| **macOS (Apple Silicon)** | `sakuramedia-macos-<版本>-arm64.dmg` | 适用于 M 系列芯片；首次打开若提示未公证，在「系统设置 → 隐私与安全性」中点击仍要打开 |
| **macOS (Intel)** | `sakuramedia-macos-<版本>-x86_64.dmg` | 适用于 Intel 芯片 Mac；同上允许运行即可 |
| **Linux (Beta)** | `sakuramedia-linux-<版本>-x86_64.flatpak` | 需先安装 Flatpak，执行 `flatpak install --user <文件>`；暂不支持内嵌网页登录，网盘库请用手动凭据方式登录 |
| **Android** | `sakuramedia-android-<版本>-release-signed.apk` | 直接安装 APK |
| **iOS** | `sakuramedia-ios-<版本>-sidestore-ready.ipa` | 需 iOS 15.0+，通过 SideStore / AltStore 或自签工具侧载 |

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
    image: tinyping/sakuramediabe:latest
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
      MALLOC_CONF: "thp:never,dirty_decay_ms:1000,muzzy_decay_ms:1000"
    volumes:
      - ./sakuramedia-data:/data
      # 改成宿主机上包含已有影片和目标媒体库的实际父目录（必须为绝对路径）：
      - /mnt:/mnt
```

::: warning 启动前核对三件事
1. 把 `- /mnt:/mnt` 左侧改成你宿主机真实的媒体盘路径（例如群晖常见为 `/volume1/video:/mnt`）。
2. 若修改了 `PUID` / `PGID` 以非 root 运行，请确保该 UID 对挂载的媒体目录拥有读写权限。
3. 内置的 **JavBus** 与 **AVMOO** 元数据插件需要容器能访问 `www.javbus.com`、`avmoo.shop`、`jp.netcdn.space`。若配置容器 `HTTP_PROXY`，务必把内网服务 IP（如 qBittorrent、索引器）一并加进 `NO_PROXY`，避免内网流量误走代理；排障详见 [元数据网络与代理 FAQ](/zh-CN/faq#元数据插件网络与代理)。
:::

### 3. 启动并登录客户端

```bash
docker compose up -d
docker compose ps
```

等 `postgres` 显示 `healthy`、`sakuramedia` 显示 `running` 后，打开客户端填写服务器地址登录：

- **后端地址**：`http://你的服务器IP:38000`（右上角可先切换中/英文界面）
- **初始账号 / 密码**：`account` / `account`

登录后第一件事：进入侧边栏 **「管理 → 系统设置 → 账号安全」** 修改默认用户名与密码；再到 **「管理 → 系统概览」** 点击右上角组件诊断条的 **「开始检测」**，确认内置元数据源返回绿色通过。

---

## 阶段 2：创建媒体库并导入第一批影片

官方镜像已预装并自动启用 5 款核心插件：**本地存储与 qBittorrent**、**JavBus 元数据**、**AVMOO 元数据**、**JavDB 排行榜**、**更多影片榜单**，无需额外安装即可直接建库导入。

### 1. 新建媒体库

打开桌面端侧边栏 **「管理 → 系统设置 → 媒体库」**，点击右上角新增，存储 Provider 选择 **「本地存储与 qBittorrent」**：

<Screenshot src="/images/guide/media-library-form.png" alt="新建本地媒体库表单" caption="填写容器内看到的媒体库正式目录与手动导入浏览根目录。" />

| 字段 | 示例填写（容器内路径） | 用途 |
|---|---|---|
| **媒体库路径** | `/mnt/media` | 影片正式入库后的托管目录（系统自动维护结构，勿手动改动内部文件） |
| **手动导入根目录** | `/mnt/av` | 手动导入已有影片时允许在界面里浏览选择的源目录 |

### 2. 导入已有影片并播放

1. 打开桌面端侧边栏 **「管理 → 媒体管理」**，切到最右侧的 **「资源导入」** 标签页（移动端位于左侧抽屉 **「资源导入」**）。
2. 选择 **「JAV 影片」→「新建导入」**，选中刚才创建的媒体库，在目录浏览器里勾选要导入的文件夹或视频文件（**首次强烈建议先选一个只有 2～3 部影片的小目录试跑**）。
3. 选择导入方式并点击 **「开始导入」**：

| 导入方式 | 行为说明 | 适用场景 |
|---|---|---|
| **保留源文件（推荐默认）** | 同挂载点优先**硬链接**（秒级完成、零额外空间、不影响做种）；跨盘自动回退为复制 | 绝大部分 NAS / PT 保种场景 |
| **导入成功后删除源文件** | 先复制进媒体库，校验入库成功后再删除源目录原件（等效移动） | 想把散乱下载目录整理进正式库并腾空间 |
| **原地导入** | 不硬链接也不复制，直接引用源文件当前路径；源文件路径变动会导致媒体失效 | 目录早已归档整齐、绝不再挪动文件 |

4. 到 **「管理 → 任务中心」** 查看实时导入进度。导入会自动从文件名识别番号并联网刮削封面、演员与剧照（识别不了的奇葩文件名可在失败条目里点「手动匹配」）。
5. 完成后点进影片详情，点击 **「播放」** 即可体验客户端解码与右侧缩略图时间轴（缩略图后台每 30 分钟自动生成，也可在任务中心手动点一次「媒体缩略图生成」立即出图）。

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
| **ARM 平台**（树莓派 / ARM NAS / Apple Silicon 等） | `tinyping/mobileclip-embed-service:cpu` | 仅以图搜图 | 最轻量（镜像约 362 MB、推理峰值约 263 MB 内存），默认单核推理即可达到约 13 张/秒，低功耗设备也能流畅运行 |
| **AMD CPU / 无核显 x86 CPU**（含无 AVX/AVX2 老旧 CPU） | `tinyping/siglip2-embed-service:cpu` | 以图搜图 + 文字搜画面 | 兼顾画面检索与自然语言文字搜画面，兼容无 AVX/AVX2 的老旧处理器；若内存紧张或只需更轻快的以图搜图，也可选 `mobileclip-embed-service:cpu` |
| **Intel 12 代以下核显**（Gen9–Gen11，如 HD 500/600、UHD 600/630） | `tinyping/siglip2-embed-service:intel` | 以图搜图 + 文字搜画面 | OpenVINO 核显加速，兼顾速度、文字搜画面与较低核显负载 |
| **Intel 12 代及以上核显**（UHD 730/770、Iris Xe、N100/N150、Arc 等） | `tinyping/joytag-embed-service:intel` | 仅以图搜图 | 448×448 高精度模型，对实拍/人物类画面以图搜图效果最佳；12 代+ 核显算力充足 |
| **NVIDIA 独显** | `tinyping/joytag-embed-service:cuda` | 仅以图搜图 | CUDA 加速（如 RTX A2000 约 23 张/秒、峰值显存约 1.1 GB），以图搜图效果最佳；如需「文字搜画面」可改用 `siglip2-embed-service:cuda` |

::: info 模型能力与资源说明
- **是否支持「文字搜画面 (`Tt`)」**：仅 **`SigLIP2`** 内置文本塔，支持自然语言文字搜画面；**`MobileCLIP`** 与 **`JoyTag`** 专注以图搜图，不带文本塔（发起文字搜图会返回 `503`）。
- **无 PyTorch、内置权重与空闲释放**：三款镜像均已内置模型权重与推理运行时（不需手动下载或挂载模型目录），且均支持空闲自动卸载推理子进程（默认 `IDLE_UNLOAD_SECONDS=300`，空闲常驻内存仅约 85–100 MB，CUDA 显存完全归零）。`MobileCLIP` 与 `JoyTag` 的 `:cpu` 镜像默认单核推理（`CPU_INFERENCE_THREADS=1`），避免拉满低配 NAS。
:::

::: code-group

```yaml [ARM 平台 (MobileCLIP CPU)]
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

```yaml [AMD / 通用 CPU (SigLIP2 CPU)]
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

```yaml [Intel 12 代以下核显 (SigLIP2 Intel)]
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

```yaml [Intel 12 代及以上核显 (JoyTag Intel)]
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
    image: tinyping/joytag-embed-service:intel
    container_name: joytag-embed
    restart: unless-stopped
    devices:
      - /dev/dri:/dev/dri
    group_add:
      - "105"   # 先在宿主机执行 getent group render 查出实际 GID 替换此处数字
    environment:
      CPU_CONCURRENCY: "1"
      IDLE_UNLOAD_SECONDS: "300"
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

- 接入 **115 网盘 / 光鸭云盘 / DMM / FC2 / 中文字幕 / 标题翻译**：阅读 [插件生态与选配指南](/zh-CN/guide/plugins)
- 掌握日常找片、漫游、时间轴播放与智能整理：进入 [使用指南](/zh-CN/manual/)
