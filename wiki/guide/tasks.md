---
outline: [2, 3]
description: "How SakuraMedia's embedded single-process scheduler executes built-in jobs, external library scans, thumbnail generation, orphan moment claims, and plugin tasks."
---

# Background Jobs & Scheduler

SakuraMedia runs all built-in scheduled jobs, plugin-registered jobs, and queued tasks inside an embedded single-process scheduler. Open **Manage → Task Center** to watch active queues in real time, trigger any runnable job manually, or inspect past run summaries and errors by date.

---

## 20 Built-In Scheduled Jobs

All jobs below run automatically on the cron schedules defined in `[scheduler]` of `config.toml`, and can also be triggered immediately from Task Center or via CLI `aps <subcommand>`:

| Job Name | CLI Subcommand (`aps ...`) | Default Schedule | Purpose |
|---|---|---|---|
| **Subscribed actor movie sync** | `sync-subscribed-actor-movies` | Daily `02:00` | Iterates over subscribed actors and calls enabled metadata plugins that support actor sync (such as R18.dev, JavBus, and AVMOO) to fetch new release metadata (never auto-subscribes movies) |
| **Auto-download subscribed missing movies** | `auto-download-subscribed-movies` | Daily `02:30` | Queries indexers for subscribed movies without valid media and submits qualifying candidates to bound download clients per your Selection policy (skips clients in quota cooldown) |
| **Media file hash backfill** | `backfill-media-file-hashes` | Daily `03:00` | Computes missing sampled file fingerprints to power cross-library duplicate detection |
| **Media content hash backfill** | `backfill-media-content-hashes` | Daily `03:15` | Queries providers implementing `StorageContentHashesProvider` to backfill native `md5` / `sha1` / `gcid` hashes (skips when none are missing) |
| **Movie similarity recompute** | `recompute-movie-similarities` | Daily `03:30` | Recomputes similar-movie results for detail pages (reports disabled and skips automatically when Qdrant is off) |
| **Media file scan** | `scan-media-files` | Daily `04:00` | Verifies whether local and cloud media files in **managed libraries** still exist (115 uses rate-limited full-library manifest reconciliation), marking missing files invalid or reviving recovered ones (external scan libraries reconcile via their own auto/manual scan jobs) |
| **Movie summary backfill** | `backfill-movie-summaries` | Daily `04:00` | Backfills missing original summaries for existing movies using summary-capable metadata sources (such as DMM / JAV321 / FC2) with zero image downloads (supports optional single movie number) |
| **Recommended moment generation** | `generate-moment-recommendations` | Daily `04:00` | Generates candidate moments shown under **Discover → Featured** |
| **Orphan moment claim** | `claim-media-points` | Daily `04:30` | Runs right after the file scan: reattaches orphan moments to the best valid media under the same movie number (defers to the next run if thumbnails are still generating) |
| **Movie title & summary translation** | `translate-movies` | Daily `04:30` | Translates movie titles and summaries in priority order (subscribed movies first, then release year and heat) using the OpenAI-compatible endpoint configured under **Metadata sources** (skips automatically when disabled) |
| **Movie stats and heat sync** | `sync-movie-stats` | Daily `05:00` | Refreshes scores, rating counts, watched/want-to-watch counts, and heat via the bound stats plugin (skips automatically if none is bound) |
| **Daily recommendation snapshot generation** | `generate-daily-recommendations` | Daily `05:00` | Generates **Today's Picks** using taste affinity, 30-day exposure dampening, and actor/series diversity caps |
| **Task record cleanup** | `cleanup-activity-records` | Daily `05:30` | Prunes old run history (default 200 per job key) and read notifications (default 3 days) |
| **STRM export sync** | `sync-strm-export` | Daily `06:00` | Incrementally exports `.strm`, `movie.nfo`, artwork, and external subtitles (skips automatically when STRM export is disabled) |
| **GFriends cache refresh** | `refresh-gfriends-filetree` | Mondays `04:00` | Refreshes the local GFriends actor portrait index cache |
| **Media thumbnail generation** | `generate-media-thumbnails` | Every `30` min | Extracts timeline keyframes for newly imported playable media |
| **Auto-scan external libraries** | `auto-scan-external-libraries` | Every `5` min | Lightweight poll that queues external scan libraries whose auto-scan interval is due (records nothing when idle) |
| **Image search index build** | `index-image-search` | Every `5` min | Encodes pending thumbnails, plot images, and covers via your vision embedding service (`MobileCLIP` / `SigLIP2` / `JoyTag`) and upserts vectors into Qdrant until the queue is empty |
| **Download task status sync** | `sync-download-tasks` | Every minute | Polls download providers to update progress and completion status |
| **Auto-import completed downloads** | `auto-import-download-tasks` | Every minute | Imports completed downloads that returned a `completed_source_ref` into their target media libraries |

---

## 5 On-Demand Maintenance Jobs

These maintenance jobs have no automatic cron schedule—trigger them manually from Task Center, **System Settings → System maintenance**, or the CLI when backfilling legacy data or updating rules:

| Job Name | CLI Subcommand (`aps ...`) | When to Use |
|---|---|---|
| **Media file tag retag** | `retag-media` | Re-evaluate automatic Media file tags across existing JAV media after changing rules (automatically skips manually edited media) |
| **Media info backfill** | `backfill-media-video-info` | Re-probe existing media missing codec, bitrate, or duration metadata |
| **Media thumbnail pack backfill** | `backfill-media-thumbnail-packs` | Archive loose legacy thumbnail files into `thumbnails.zip` packs to save filesystem inodes |
| **Movie asset pack backfill** | `backfill-movie-asset-packs` | Archive existing covers, thin covers, and plot images into `assets.zip` packs |
| **Tag language normalization** | `normalize-tag-names` | Merge synonyms and normalize existing movie tag names to match the active account language |

---

## Queue Concurrency Lanes & Mutual Exclusion

To keep heavy operations from starving each other or colliding on writes, the scheduler isolates work into six lanes:

- **`default` lane (default concurrency `4`)**: Handles the scheduled sync, thumbnail, and indexing jobs above; configurable via `scheduler.worker_default_concurrency`.
- **`import` lane (fixed concurrency `2`)**: Dedicated to manual and automated **Media library import (`library_import`)** jobs.
- **`scan` lane (fixed concurrency `2`)**: Dedicated to **External library scan (`external_library_scan`)** and **Unmatched media retry (`external_library_unmatched_retry`)** jobs.
- **`transfer` lane (strictly serial `1`)**: Dedicated to **Media storage transfer (`media_storage_transfer`)** jobs.
- **`batch` lane (strictly serial `1`)**: Dedicated to user-triggered bulk deletes and collection updates (**Batch operation (`batch_operation`)**).
- **`redownload` lane (strictly serial `1`)**: Dedicated to **Download resource batch redownload (`download_resource_batch_redownload`)**, keeping long redownload queues from blocking regular batch operations.

Scheduled and manual runs for the same `task_key` are mutually exclusive—an already-running job will never double-queue. On container restart, interrupted runs are automatically recovered and their cleanup hooks execute safely.
