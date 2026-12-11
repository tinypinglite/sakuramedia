---
outline: [2, 3]
---

# 后台任务与调度

SakuraMedia 采用单进程内嵌调度器运行全部宿主定时任务、插件注册任务与队列作业。你可以在 **「管理 → 任务中心」** 实时查看运行中队列、一键手动触发任意可执行任务，或按日期翻查历史执行结果与报错明细。

---

## 20 项内置定时任务

以下任务按 `config.toml` 中 `[scheduler]` 的 Cron 周期自动调度，也均支持在任务中心或通过 CLI `aps <命令名>` 手动立即触发：

| 任务名称 | CLI 子命令 (`aps ...`) | 默认周期 | 核心职责 |
|---|---|---|---|
| **订阅演员影片同步** {#订阅演员影片同步} | `sync-subscribed-actor-movies` | 每天 `02:00` | 遍历已订阅女优，调用支持演员作品同步的启用元数据插件（如 JavBus、AVMOO）增量补齐新作资料（不自动订阅影片） |
| **已订阅缺失影片自动下载** | `auto-download-subscribed-movies` | 每天 `02:30` | 为已订阅且无有效媒体的影片检索索引器，按选种策略挑出候选提交给绑定下载器（自动避开配额冷却中的下载器） |
| **媒体文件哈希补算** | `backfill-media-file-hashes` | 每天 `03:00` | 为缺少采样指纹的媒体补算哈希，支撑跨库重复文件识别 |
| **媒体原生内容哈希补齐** | `backfill-media-content-hashes` | 每天 `03:15` | 调用支持 `StorageContentHashesProvider` 的存储插件补齐存量媒体的 `md5` / `sha1` / `gcid`（无缺失时自动跳过） |
| **影片相似度重算** | `recompute-movie-similarities` | 每天 `03:30` | 重算影片详情页的相似影片结果（关闭 Qdrant 时显示未启用并自动跳过） |
| **媒体文件巡检** | `scan-media-files` | 每天 `04:00` | 巡检本地与网盘媒体源是否仍然有效（115 采用整库远端清单限速对账），及时标记失效或恢复有效状态 |
| **影片存量简介补全** | `backfill-movie-summaries` | 每天 `04:00` | 按元数据源简介能力（如 DMM / FC2）零图片下载为存量缺失简介影片补齐原文简介（支持传入番号单部触发） |
| **推荐时刻生成** | `generate-moment-recommendations` | 每天 `04:00` | 生成「发现 → 精选」中的推荐时刻候选 |
| **孤儿时刻认领** | `claim-media-points` | 每天 `04:30` | 紧随文件巡检之后执行：将失去原媒体的孤儿时刻自动挂回同番号最优有效媒体（若目标缩略图仍在生成则顺延下一轮） |
| **影片标题与简介翻译** | `translate-movies` | 每天 `04:30` | 按订阅优先、发行年份与热度顺序，调用「系统设置 → 元数据源」配置的 OpenAI 兼容接口翻译影片标题与简介（未启用时自动跳过） |
| **影片互动数与热度同步** | `sync-movie-stats` | 每天 `05:00` | 调用已绑定的互动数插件刷新评分人数、想看/看过与热度（未绑定插件时自动跳过） |
| **每日推荐快照生成** | `generate-daily-recommendations` | 每天 `05:00` | 综合个人口味权重、30 天曝光去重与多样性上限生成「今日推荐」 |
| **任务记录清理** | `cleanup-activity-records` | 每天 `05:30` | 按保留条数（默认每类 200 条）与已读天数（默认 3 天）清理旧运行记录与已读通知 |
| **STRM 导出同步** | `sync-strm-export` | 每天 `06:00` | 增量导出 `.strm`、`movie.nfo`、封面与外挂字幕（未开启 STRM 导出时自动跳过） |
| **GFriends 缓存刷新** | `refresh-gfriends-filetree` | 每周一 `04:00` | 刷新本地 GFriends 女优头像索引树缓存 |
| **媒体缩略图生成** | `generate-media-thumbnails` | 每 `30` 分钟 | 为新入库的可播放媒体抽取时间轴缩略图 |
| **外部扫描库定时轮询** | `auto-scan-external-libraries` | 每 `5` 分钟 | 轻量轮询开启了自动扫描且已到期的外部扫描媒体库，并入队扫描任务（无到期库时不记运行记录） |
| **图像搜索索引构建** | `index-image-search` | 每 `5` 分钟 | 将待索引的缩略图、剧情图与影片封面送入视觉向量服务（`MobileCLIP` / `SigLIP2` / `JoyTag`）提取向量并写入 Qdrant，直至队列清空 |
| **下载任务状态同步** | `sync-download-tasks` | 每分钟 | 轮询各下载器 Provider 同步最新下载进度与完成状态 |
| **已完成下载自动导入** | `auto-import-download-tasks` | 每分钟 | 将下载器已完成且返回 `completed_source_ref` 的任务送入目标媒体库自动入库 |

---

## 5 项按需手动维护任务

以下维护任务不设自动定时，仅在需要回填存量数据或修改规则后从任务中心 / CLI 手动触发：

| 任务名称 | CLI 子命令 (`aps ...`) | 适用场景 |
|---|---|---|
| **媒体文件标签重算** | `retag-media` | 修改「媒体文件标签」自动匹配规则后，为存量 JAV 媒体批量重新打标（自动跳过人工接管过的媒体） |
| **媒体信息回填** | `backfill-media-video-info` | 为存量缺少编码、码率或时长元信息的媒体重新探测回填 |
| **媒体缩略图打包回填** | `backfill-media-thumbnail-packs` | 将历史版本遗留的零散缩略图单文件归档打包为 `thumbnails.zip`，降低磁盘 inode 占用 |
| **影片图片打包回填** | `backfill-movie-asset-packs` | 将存量封面、薄封面与剧情图归档打包为 `assets.zip` |
| **标签语言归一** | `normalize-tag-names` | 按当前账号界面语言对已有影片标签做同义合并与名称归一 |

---

## 队列并发道与互斥规则

为了防止高负载任务互相阻塞或写冲突，调度器内部划分为六条隔离并发道：

- **`default` 道（默认并发 `4`）**：运行上述常规同步、缩略图与索引任务，可通过 `scheduler.worker_default_concurrency` 调整。
- **`import` 道（固定并发 `2`）**：专跑用户提交与自动触发的 **媒体库导入（`library_import`）**。
- **`scan` 道（固定并发 `2`）**：专跑 **外部扫描媒体库增量对账（`external_library_scan`）** 与 **未匹配媒体批量重试（`external_library_unmatched_retry`）**。
- **`transfer` 道（单并发串行 `1`）**：专跑 **跨存储媒体迁移（`media_storage_transfer`）**。
- **`batch` 道（单并发串行 `1`）**：专跑用户发起的批量删除、合集批量增删等 **批量操作（`batch_operation`）**。
- **`redownload` 道（单并发串行 `1`）**：专跑 **下载资源库批量重投（`download_resource_batch_redownload`）**，避免长耗时重投阻塞常规批量操作。

同一 `task_key` 的定时触发与手动触发严格互斥，已在运行中时不会重复排队；容器重启时会自动回收中断状态并执行业务恢复钩子。
