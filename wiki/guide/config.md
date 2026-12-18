---
outline: [2, 3]
description: "Complete config.toml reference for SakuraMedia backend paths, database, media size limits, thumbnail generation, clip duration, scheduler, and optional services."
---

# Configuration (`config.toml`)

The backend configuration file lives at `/data/config/config.toml` inside the container (`./sakuramedia-data/config/config.toml` on the host if you followed Quick Start). All paths below refer to **paths inside the backend container**.

::: tip What lives in the database instead?
Frequently managed settings—including **Storage connections, Media libraries, Download clients, Indexers, Selection policy, Media file tags, Metadata field priorities, Movie translation settings, STRM export settings, login credentials, and API keys**—are stored directly in PostgreSQL and take effect immediately when saved in **System Settings**, not in `config.toml`.
:::

---

## Section Overview

- Root level: `enable_docs`
- `[database]` · `[auth]` · `[media]` · `[metadata]` · `[plugins]`
- `[scheduler]` · `[downloads]` · `[logging]` · `[image_search]` · `[qdrant]`

`[auth]`, `[plugins]`, and root-level `enable_docs` are protected sections and cannot be overwritten through the generic configuration PATCH API.

---

## `enable_docs`

```toml
enable_docs = false
```

Controls whether FastAPI's Swagger / ReDoc API docs are exposed. Keep `false` in daily use; set `true` and restart the container temporarily when debugging integrations.

## `[database]` {#database}

```toml
[database]
engine = "postgres"
url = "postgresql://sakuramedia:sakuramedia@postgres:5432/sakuramedia"
```

| Key | Default | Description |
|---|---|---|
| `engine` | `"postgres"` | Database engine (PostgreSQL only) |
| `url` | `"postgresql://sakuramedia:sakuramedia@postgres:5432/sakuramedia"` | Connection string; leave unchanged when using the bundled `postgres` service in Compose |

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

| Key | Default | Description |
|---|---|---|
| `username` / `password` | `"account"` | Initial credentials seeded on first database initialization; change via **System Settings → Account security** or reset via CLI `reset-account` |
| `secret_key` | `""` | JWT signing key; auto-generated with high entropy and persisted on first boot when blank |
| `algorithm` | `"HS256"` | JWT signing algorithm |
| `access_token_expire_minutes` | `43200` | Access token lifetime (default 30 days) |
| `refresh_token_expire_minutes` | `10080` | Refresh token lifetime (default 7 days) |
| `file_signature_secret` | `""` | Signing secret for media streams, cached images, and subtitle URLs; auto-generated and persisted on first boot |

## `[media]` {#media}

```toml
[media]
allowed_min_video_file_size = 268435456
import_image_root_path = "/data/cache/assets"
# temp_dir = "/tmp/sakuramedia"
media_clip_root_path = "/data/media-clips"
media_clip_max_duration_seconds = 900
```

| Key | Default | Description |
|---|---|---|
| `allowed_min_video_file_size` | `268435456` | Minimum video file size for import (default `256 MiB`) to skip bundled trailers and samples |
| `import_image_root_path` | `"/data/cache/assets"` | Root directory for cached covers, plot images, and thumbnails |
| `temp_dir` | `None` | Temporary directory used during thumbnail frame extraction; defaults to `import_image_root_path/.tmp` when unset (point to a host `tmpfs` mount to reduce overlay/disk writes) |
| `media_clip_root_path` | `"/data/media-clips"` | Storage directory for standalone user-created MP4 clips |
| `media_clip_max_duration_seconds` | `900` | Maximum allowed length of a single clip (default 15 minutes) |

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

| Key | Default | Description |
|---|---|---|
| `gfriends_filetree_url` | jsDelivr URL | Remote URL for the GFriends actor portrait index tree |
| `gfriends_cdn_base_url` | jsDelivr base URL | CDN base URL for downloading GFriends actor portraits |
| `gfriends_filetree_cache_path` | `"/data/cache/gfriends/..."` | Persistent local cache path for the index tree |
| `gfriends_bundled_filetree_path` | `"/app/metadata-data/..."` | Read-only seed index bundled inside the image (offline fallback on first boot) |
| `gfriends_filetree_cache_ttl_hours` | `168` | Local index cache TTL (default 7 days) |
| `import_metadata_max_workers` | `3` | Concurrent worker threads when scraping metadata during batch imports |

Outbound requests to metadata sites and GFriends follow the container's `HTTP_PROXY` / `HTTPS_PROXY` / `NO_PROXY` environment variables. Connections to `Qdrant` and vision embedding services (`MobileCLIP` / `SigLIP2` / `JoyTag`) always connect directly and bypass container HTTP proxies.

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

| Key | Description |
|---|---|
| `root_dir` | Plugin installation directory (default `/data/plugins`) |
| `enabled` | Ordered list of enabled plugin IDs (sets the global default order for metadata sources; 6-slot field priorities and built-in translation settings live in the database and take effect immediately) |
| `stats_source` | Single plugin ID providing movie stats/heat; frontend hides heat metrics when unset |
| `review_source` | Single plugin ID providing movie user reviews; frontend hides the review section when unset |
| `job_crons` / `settings` | Cron overrides for plugin-registered jobs and plugin-private settings (namespaced by `plugin_id`) |

Manage plugins visually under **System Settings → Plugins** and **System Settings → Metadata sources**—manual edits are rarely needed.

## `[scheduler]` {#scheduler}

Controls concurrency, cron schedules, and history retention for the built-in single-process scheduler:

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

| Key | Default | Description |
|---|---|---|
| `enabled` | `true` | Enable or disable the built-in background scheduler |
| `worker_default_concurrency` | `4` | Max workers for the default lane (`1–32`; `import` and `scan` lanes are fixed at `2`, while `transfer`, `batch`, and `redownload` lanes are strictly serial at `1`) |
| `log_dir` | `"/data/logs"` | Directory for per-run task logs |
| `*_cron` | See above | Five-field cron expressions for built-in scheduled jobs; see [Background Jobs & Scheduler](/guide/tasks) for details |
| `activity_task_run_retention_per_key` | `200` | Maximum run history records kept per job key |
| `activity_notification_read_retention_days` | `3` | Days to retain read notifications |

## `[downloads]` {#downloads}

```toml
[downloads]
subscription_search_fresh_days = 90
subscription_search_stale_attempt_limit = 3
torznab_timeout_seconds = 60.0
```

| Key | Default | Description |
|---|---|---|
| `subscription_search_fresh_days` | `90` | Releases newer than this many days keep searching without decrementing retry attempts |
| `subscription_search_stale_attempt_limit` | `3` | Consecutive fruitless rounds before an older movie moves to **Abandoned** until manually reset (policy-filtered or errored lookups do not count) |
| `torznab_timeout_seconds` | `60.0` | Timeout in seconds per indexer search request |

Configure detailed size bounds, seeder minimums, and keyword rules under **System Settings → Selection policy** in the client.

## `[logging]`

```toml
[logging]
level = "INFO"
```

Supported log levels: `DEBUG`, `INFO`, `WARNING`, `ERROR`, `CRITICAL`.

## `[image_search]` & `[qdrant]`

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

- **Two independent toggles**: Edit both toggles and URLs directly in **System Settings → Advanced settings**, save, and restart the backend.
  - `[qdrant].enabled`: Enables vector store access and vector-based similar-movie computation (works on its own without deploying a vision embedding container).
  - `[image_search].enabled`: Enables visual frame search, text-to-frame search (requires `SigLIP2`), and cross-visual Roam cards (**requires `[qdrant].enabled = true`**).
- `inference_base_url`: Defaults to `http://siglip2-embed:8080`; change to `http://joytag-embed:8080` or `http://mobileclip-embed:8080` when deploying `JoyTag` or `MobileCLIP`. See [Quick Start: Recommended Model by Hardware](/guide/quick-start#optional-image-search).
- `index_upsert_batch_size`: Batch size pulled per loop for thumbnails, plot images, and covers; each job run loops until the pending queue is completely drained.

---

## Environment Variables (Telemetry, Proxy & Web Bundle) {#environment-variables}

- `SAKURAMEDIA_TELEMETRY_ENABLED`: Anonymous heartbeat telemetry is enabled by default to help track version and plugin compatibility; set to `false` on the backend container and restart to disable it completely.
- `HTTP_PROXY` / `HTTPS_PROXY` / `NO_PROXY`: Controls outbound proxy routing for metadata sites, GFriends, and cloud drives; see [Quick Start](/guide/quick-start) and [Proxy FAQ](/faq#metadata-network-proxy).
- `SAKURAMEDIA_WEB_DIR`: Overrides the static Web directory served on the backend port. Resolution order is `SAKURAMEDIA_WEB_DIR` → `/data/web` → bundled `/app/web`; if no valid `index.html` is found, `/` falls back to the status landing page. **The built-in Web edition is not recommended (untested, no guarantee of feature availability)**—please install the native client for your platform.
