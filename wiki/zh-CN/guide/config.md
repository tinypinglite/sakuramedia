---
outline: [2, 3]
description: "SakuraMedia 后端 config.toml 完整配置字典：路径、数据库、最小视频体积、缩略图、切片最长时长、调度器与可选向量服务参数。"
---

# 配置字典 (config.toml)

后端运行配置文件位于容器内的 `/data/config/config.toml`（对应快速开始挂载的 `./sakuramedia-data/config/config.toml`）。文中所有路径均指**后端容器内路径**。

::: tip 哪些配置存在数据库里？
日常高频调整的业务配置——包括 **存储连接、媒体库、下载器、索引器、选种策略、媒体文件标签、元数据字段优先源、影片标题与简介翻译配置、STRM 导出配置、登录账号密码与 API 密钥**——均直接持久化在 PostgreSQL 数据库中，在客户端「系统设置」保存即可实时生效，不写进 `config.toml`。
:::

---

## 结构总览

- 根级：`enable_docs`
- `[database]` · `[auth]` · `[media]` · `[metadata]` · `[plugins]`
- `[scheduler]` · `[downloads]` · `[logging]` · `[image_search]` · `[qdrant]`

其中 `[auth]`、`[plugins]` 与根级 `enable_docs` 属于受保护段，不支持通过通用配置 PATCH 接口直接覆写。

---

## `enable_docs`

```toml
enable_docs = false
```

控制是否暴露 FastAPI 的 Swagger / ReDoc 接口文档页面。日常运行保持 `false`，联调排障时可临时改为 `true` 并重启容器。

## `[database]` {#database}

```toml
[database]
engine = "postgres"
url = "postgresql://sakuramedia:sakuramedia@postgres:5432/sakuramedia"
```

| 字段 | 默认值 | 说明 |
|---|---|---|
| `engine` | `"postgres"` | 数据库引擎，固定为 PostgreSQL |
| `url` | `"postgresql://sakuramedia:sakuramedia@postgres:5432/sakuramedia"` | 数据库连接串；使用同 Compose 内置 `postgres` 服务时无需改动 |

## `[auth]`

```toml
[auth]
username = "account"
password = "account"
secret_key = ""
algorithm = "HS256"
access_token_expire_minutes = 43200
refresh_token_expire_minutes = 10080
file_signature_secret = ""
```

| 字段 | 默认值 | 说明 |
|---|---|---|
| `username` / `password` | `"account"` | 首次初始化建表时的初始账号密码；建表后请在客户端「系统设置 → 账号安全」修改，或用 CLI `reset-account` 重置 |
| `secret_key` | `""` | JWT 签名密钥；留空时首次启动自动生成高强度随机值并落盘 |
| `algorithm` | `"HS256"` | JWT 签名算法 |
| `access_token_expire_minutes` | `43200` | Access Token 有效期（默认 30 天） |
| `refresh_token_expire_minutes` | `10080` | Refresh Token 有效期（默认 7 天） |
| `file_signature_secret` | `""` | 媒体流、缓存图片与字幕 URL 签名密钥；首次启动自动生成并持久化 |

## `[media]` {#media}

```toml
[media]
allowed_min_video_file_size = 268435456
import_image_root_path = "/data/cache/assets"
# temp_dir = "/tmp/sakuramedia"
media_clip_root_path = "/data/media-clips"
media_clip_max_duration_seconds = 900
```

| 字段 | 默认值 | 说明 |
|---|---|---|
| `allowed_min_video_file_size` | `268435456` | 导入视频的最小文件体积（默认 `256 MiB`），用于自动跳过随片附带的预告/样本小视频 |
| `import_image_root_path` | `"/data/cache/assets"` | 封面、剧照与缩略图缓存根目录 |
| `temp_dir` | `None` | 缩略图抽帧临时目录；未设置时默认落在 `import_image_root_path/.tmp`，若宿主机挂载了 `tmpfs` 可指向该路径减少中转写盘 |
| `media_clip_root_path` | `"/data/media-clips"` | 用户圈选生成的独立切片 MP4 存放目录 |
| `media_clip_max_duration_seconds` | `900` | 单段切片允许圈选的最大时长（默认 15 分钟） |

## `[metadata]` {#metadata}

```toml
[metadata]
gfriends_filetree_url = "https://cdn.jsdelivr.net/gh/xinxin8816/gfriends/Filetree.json"
gfriends_cdn_base_url = "https://cdn.jsdelivr.net/gh/xinxin8816/gfriends"
gfriends_filetree_cache_path = "/data/cache/gfriends/gfriends-filetree.json"
gfriends_bundled_filetree_path = "/app/metadata-data/gfriends-filetree.json.gz"
gfriends_filetree_cache_ttl_hours = 168
import_metadata_max_workers = 3
```

| 字段 | 默认值 | 说明 |
|---|---|---|
| `gfriends_filetree_url` | jsDelivr 地址 | GFriends 演员头像索引树远程地址 |
| `gfriends_cdn_base_url` | jsDelivr 根地址 | GFriends 头像文件下载 CDN 根地址 |
| `gfriends_filetree_cache_path` | `"/data/cache/gfriends/..."` | 本地持久化缓存路径 |
| `gfriends_bundled_filetree_path` | `"/app/metadata-data/..."` | 镜像内置只读种子索引（首次离线启动兜底） |
| `gfriends_filetree_cache_ttl_hours` | `168` | 本地索引树缓存有效期（默认 7 天） |
| `import_metadata_max_workers` | `3` | 批量导入影片时并发抓取元数据的线程数 |

外部元数据站点与 GFriends 请求统一跟随容器环境变量 `HTTP_PROXY` / `HTTPS_PROXY` / `NO_PROXY`；`Qdrant` 与视觉向量服务（`MobileCLIP` / `SigLIP2` / `JoyTag`）连接始终直连，不走容器 HTTP 代理。

## `[plugins]` {#plugins}

```toml
[plugins]
root_dir = "/data/plugins"
enabled = []
job_crons = {}
settings = {}
# stats_source = "sakuramedia_javlibrary_metadata"
# review_source = "sakuramedia_javlibrary_metadata"
```

| 字段 | 说明 |
|---|---|
| `root_dir` | 插件安装目录（默认 `/data/plugins`） |
| `enabled` | 当前启用的插件 ID 顺序列表（同时决定元数据源的全局默认顺序；6 槽位字段优先源与内置翻译配置存库管理，保存后实时生效） |
| `stats_source` | 影片互动数与热度的唯一来源插件 ID；未绑定时前端自动隐藏热度指标 |
| `review_source` | 影片评论的唯一来源插件 ID；未绑定时前端隐藏评论区 |
| `job_crons` / `settings` | 各插件注册任务的 cron 覆盖值与插件私有配置（按 `plugin_id` 命名空间隔离） |

日常通过「系统设置 → 插件」与「系统设置 → 元数据源」可视化管理即可，无需手改此段。

## `[scheduler]` {#scheduler}

控制内置单进程调度器的并发度、定时周期与历史记录清理策略：

```toml
[scheduler]
enabled = true
worker_default_concurrency = 4
log_dir = "/data/logs"
actor_subscription_sync_cron = "0 2 * * *"
subscribed_movie_auto_download_cron = "30 2 * * *"
download_task_sync_cron = "* * * * *"
download_task_auto_import_cron = "* * * * *"
media_file_hash_backfill_cron = "0 3 * * *"
media_content_hash_backfill_cron = "15 3 * * *"
movie_similarity_recompute_cron = "30 3 * * *"
media_file_scan_cron = "0 4 * * *"
movie_summary_backfill_cron = "0 4 * * *"
external_library_auto_scan_cron = "*/5 * * * *"
moment_recommendation_generate_cron = "0 4 * * *"
media_point_claim_cron = "30 4 * * *"
movie_translation_cron = "30 4 * * *"
movie_stats_sync_cron = "0 5 * * *"
daily_recommendation_generate_cron = "0 5 * * *"
activity_cleanup_cron = "30 5 * * *"
strm_export_sync_cron = "0 6 * * *"
gfriends_filetree_refresh_cron = "0 4 * * 1"
media_thumbnail_cron = "*/30 * * * *"
image_search_index_cron = "*/5 * * * *"
activity_task_run_retention_per_key = 200
activity_notification_read_retention_days = 3
```

| 字段 | 默认值 | 说明 |
|---|---|---|
| `enabled` | `true` | 是否启动内置后台任务调度器 |
| `worker_default_concurrency` | `4` | 默认并发道的工作线程上限（范围 `1～32`；`import` 与 `scan` 道固定 `2`，`transfer`、`batch` 与 `redownload` 道固定 `1` 串行） |
| `log_dir` | `"/data/logs"` | 任务独立运行日志目录 |
| `*_cron` | 见上方示例 | 各内置定时任务的五段式 Cron 表达式，完整用途见 [后台任务与调度](/zh-CN/guide/tasks) |
| `activity_task_run_retention_per_key` | `200` | 每类任务最多保留的历史运行记录条数 |
| `activity_notification_read_retention_days` | `3` | 已读通知保留天数 |

## `[downloads]` {#downloads}

```toml
[downloads]
subscription_search_fresh_days = 90
subscription_search_stale_attempt_limit = 3
torznab_timeout_seconds = 60.0
```

| 字段 | 默认值 | 说明 |
|---|---|---|
| `subscription_search_fresh_days` | `90` | 发行未满该天数的新片在搜不到资源时不扣减重试次数，持续蹲守 |
| `subscription_search_stale_attempt_limit` | `3` | 老片连续无可用资源达到上限后转入「已放弃」，需手动重置才开启下一轮（因选种策略过滤或网络报错不扣次数） |
| `torznab_timeout_seconds` | `60.0` | 单次索引器搜索请求超时秒数 |

详细的候选体积、做种数与关键词规则请在客户端 **「系统设置 → 选种策略」** 中配置。

## `[logging]`

```toml
[logging]
level = "INFO"
```

日志级别支持 `DEBUG`、`INFO`、`WARNING`、`ERROR`、`CRITICAL`。

## `[image_search]` 与 `[qdrant]`

```toml
[image_search]
enabled = false
inference_base_url = "http://siglip2-embed:8080"
inference_timeout_seconds = 120.0
inference_connect_timeout_seconds = 3.0
inference_api_key = ""
inference_batch_size = 16
session_ttl_seconds = 600
default_page_size = 20
max_page_size = 100
search_scan_batch_size = 100
index_upsert_batch_size = 500

[qdrant]
enabled = false
url = "http://qdrant:6333"
api_key = ""
```

- **双开关分工**：桌面端可在「系统设置 → 高级设置」直接开关并修改连接地址，保存后重启后端生效。
  - `[qdrant].enabled`：控制向量库连接与基于向量的相似影片计算（仅开此项即可使用向量相似影片，无需部署视觉向量服务）。
  - `[image_search].enabled`：控制以图搜图、文字搜画面（需 `SigLIP2`）及视觉跨界推荐，**要求同时开启 `[qdrant].enabled`**。
- `inference_base_url`：默认 `http://siglip2-embed:8080`；若按硬件改用 `JoyTag` 或 `MobileCLIP` 容器，对应修改为 `http://joytag-embed:8080` 或 `http://mobileclip-embed:8080`。硬件选型详见 [快速开始：视觉向量模型选型](/zh-CN/guide/quick-start#optional-image-search)。
- `index_upsert_batch_size`：单轮循环分别拉取待索引缩略图、剧情图与封面图的批大小；单次任务会循环消费直至待索引队列清空。

---

## 环境变量说明（遥测、代理与网页包） {#environment-variables}

- `SAKURAMEDIA_TELEMETRY_ENABLED`：后端默认开启匿名遥测心跳以辅助版本与插件兼容性统计；在容器环境变量中设置为 `false` 并重启服务即可完全关闭。
- `HTTP_PROXY` / `HTTPS_PROXY` / `NO_PROXY`：控制元数据站点、GFriends 与网盘等外网访问分流，配置方式见 [快速开始](/zh-CN/guide/quick-start) 与 [代理 FAQ](/zh-CN/faq#元数据插件网络与代理)。
- `SAKURAMEDIA_WEB_DIR`：指定后端单端口托管的网页版静态资源目录。解析顺序为 `SAKURAMEDIA_WEB_DIR` → `/data/web` → 镜像内置 `/app/web`；若目标目录下不存在有效的 `index.html`，根路径自动回退到原有的服务状态着陆页。**内置网页版不建议使用（未经测试、不保证任何功能可用性）**，日常使用请优先安装对应平台的原生客户端。
