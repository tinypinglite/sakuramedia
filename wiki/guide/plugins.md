---
outline: [2, 3]
description: "Overview of SakuraMedia backend plugins (Host API 18–20) covering storage providers (Local, 115, Guangya), downloaders, 9 metadata scrapers, rankings, and subtitle fetchers."
---

# Plugin Ecosystem & Guide

SakuraMedia's storage backends, downloaders, metadata scrapers, rankings, subtitle fetchers, and automation rules all run as modular **backend plugins**. The current host contract is **Host API 20** (compatible with **18–20**; plugins using only download quota declare `19`, while content hashes, storage connection split, external scan, and two-stage metadata scraping require `20`).

## Built-In Plugins vs. Plugin Market

Official Docker images come with **14 essential plugins pre-installed and enabled** (3 storage & download providers, 9 metadata sources, and 2 ranking plugins), giving you local disks plus 115 / Guangya Cloud drives, multi-source metadata scraping (including automatic first-boot sync for R18.dev's offline dataset), rankings, and JavLibrary stats/reviews out of the box. Upgrading the backend image automatically updates these 14 bundled plugins while preserving your settings and plugin `data/` directories.

To add actor profile enrichment, subtitle fetching, JavDB reviews, or extra discovery/ranking feeds, install plugins straight from the client:

1. On desktop, open **Manage → System Settings → Plugins → Plugin market** (on mobile, open the drawer, tap **Plugins**, and enter the market at the bottom).
2. Find a plugin and click **Install** (or **Update** when a newer release is available). In offline environments, upload a `.zip` package manually under the **Installed** tab.
3. After installing, updating, or changing plugin settings, click **Restart now** when prompted (or restart the `sakuramedia` container) to load the changes.

::: warning Security note for community plugins
Plugins execute inside the backend Python process. The Plugin market lists both official plugins and third-party plugins marked with a **Community** badge—review a community plugin's public repository and source trust before installing it.
:::

---

## Plugin Catalog Reference

### 1. Storage & Download Providers

All three official storage providers ship pre-installed in the Docker image. Add your local disks or 115 / Guangya Cloud accounts under **System Settings → Storage Connections**, then create **Managed** or **Scan** libraries under **Media libraries**. For offline or automatic downloads, create a downloader bound to a **managed library** under **Download clients**.

| Plugin Name | Plugin ID | Built-In | Capabilities |
|---|---|---|---|
| **Local Storage & qBittorrent** | `sakuramedia_local_provider` | **Yes** | Mount local/NAS paths; hardlink, copy, or in-place import; external read-only scan (with NFO & sidecar images/subtitles); qBittorrent downloads; proxy streaming; thumbnails, clips, and instant-transfer migration out to 115 / Guangya managed libraries |
| **115 Cloud Drive** | `sakuramedia_115_provider` | **Yes** | Shared storage connection (no session conflicts); browse/import & external read-only scan (online scraping); 115 cloud offline downloads (quota-cooldown aware); 302 direct or proxy playback; thumbnails, clips, and bidirectional managed instant-transfer migration (source & target) |
| **Guangya Cloud Drive** | `sakuramedia_guangyapan_provider` | **Yes** | Shared storage connection; browse/import & external read-only scan (online scraping); magnet/torrent cloud downloads; 302 direct or proxy playback; thumbnails, clips, and bidirectional managed instant-transfer migration (source & target) |

### 2. Movie & Actor Metadata

When multiple metadata plugins are enabled, SakuraMedia first **routes** each movie number to matching plugins by number kind and prefix (for example, `FC2-*` routes exclusively to FC2 / FC2CMADB / FC2DB), then fetches concurrently and **merges fields across sources** using the global order and **6-slot field priority sources** (Base info, Title, Summary, Cover & plot images, Actors, Tags) under **System Settings → Metadata sources**. If you want to replace or fill individual fields for a specific movie, open **Manual scrape** on its detail page to preview a single source and cherry-pick fields (see [Single-Source Manual Scrape](/manual/subscriptions#manual-scrape)).

The same page also provides **built-in movie title & summary translation** (any OpenAI-compatible API, supporting nightly batch runs and one-click manual translation on movie detail pages; when upgrading from older releases with the legacy `sakuramedia_movie_scrape_translate` plugin enabled, its settings migrate automatically once and the old plugin is disabled) and stats/review source bindings (fresh images automatically bind built-in `JavLibrary` on first boot).

| Plugin Name | Plugin ID | Built-In | Coverage & Notes |
|---|---|---|---|
| **R18.dev** | `sakuramedia_r18dev_metadata` | **Yes** | Default #1 source (auto-promoted on first install); millisecond local lookups from a weekly offline slim SQLite snapshot covering FANZA/DMM standard & amateur archives in Japanese/English, with **subscribed actor movie sync**; auto-syncs in the background on first boot and skips safely until ready (no synopsis—filled by other sources) |
| **JavBus** | `sakuramedia_javbus_metadata` | **Yes** | Default #2 source; covers standard and uncensored numbers (excludes `FC2-*`), provides base info, cast, tags, covers, and plot images, and supports **subscribed actor movie sync** (no synopsis) |
| **JavLibrary** | `sakuramedia_javlibrary_metadata` | **Yes** | Default #3 source; covers standard numbers and also serves as the default **stats/heat** and **user review** provider (auto-bound on first install; no synopsis or series) |
| **DMM / FANZA** | `sakuramedia_dmm_metadata` | **Yes** | Default #4 source; official Japanese catalog for standard releases with full fields and **original Japanese synopses** (requires Japan-reachable network or proxy; automatically merges synopses alongside higher-ranked sources) |
| **AVMOO** | `sakuramedia_avmoo_metadata` | **Yes** | Default #5 source; covers standard releases with multilingual fields and **subscribed actor movie sync** (no synopsis) |
| **JAV321** | `sakuramedia_jav321_metadata` | **Yes** | Default #6 source; covers DMM, MGS amateur, VR, and selected uncensored series with covers, plot images, and Japanese synopses for older/amateur releases (no director field) |
| **FC2** | `sakuramedia_fc2_metadata` | **Yes** | Default #7 source; routed to FC2 numbers only; fetches title, Japanese synopsis, tags, cover, and sample stills from official FC2 product pages (official pages do not list actors) |
| **FC2CMADB** | `sakuramedia_fc2cmadb_metadata` | **Yes** | Default #8 source; routed to FC2 numbers only; runs alongside FC2 to fill in actor associations, tags, and covers |
| **FC2DB** | `sakuramedia_fc2db_metadata` | **Yes** | Default #9 source; routed to FC2 numbers only; high actor coverage alongside seller and tag fields (no synopsis or plot images) |
| **Actor Metadata Enrichment** | `sakuramedia_actor_metadata` | No | Enriches local actor profiles from AVMOO first, then JavBus, filling birthday, height, measurements, cup size, birthplace, and blood type (fills empty fields only—never overwrites manual edits) |

### 3. Rankings, Discovery & Reviews

| Plugin Name | Plugin ID | Built-In | Capabilities |
|---|---|---|---|
| **JavDB Rankings** | `sakuramedia_javdb_ranking` | **Yes** | Periodically syncs JavDB trending, top-rated, censored, uncensored, FC2, and TOP250 boards into **Discover → Rankings** (requires a JavDB account in plugin settings; solves login captchas locally via built-in ONNX model) |
| **More Movie Rankings** | `sakuramedia_more_rank_movies` | **Yes** | Syncs MissAV daily/weekly/monthly trending charts plus JavLibrary top-rated and most-wanted charts |
| **More Movie Discovery** | `sakuramedia_new_more_movies` | No | Anonymously tracks latest JavDB censored releases and imports historical DMM bookmark charts to expand discovery |
| **JavDB Reviews** | `sakuramedia_javdb_comment` | No | Fetches paginated JavDB user reviews (latest/hottest) by movie number; requires a JavDB account, uses built-in local ONNX captcha recognition, and shares the login session with JavDB Rankings (built-in `JavLibrary` remains the default account-free review source) |
| **JavRanking** *(Community)* | `sakuramedia_javranking` | No | Community-maintained third-party ranking feed |

### 4. Subtitles & Automation {#subtitles-automation}

| Plugin Name | Plugin ID | Built-In | Capabilities |
|---|---|---|---|
| **SubtitleCat Chinese Subtitles** | `sakuramedia_subtitlecat` | No | Fetches external `zh-CN` subtitles for imported movies—supports one-click manual fetch on detail pages and scheduled checks for subscribed movies |
| **Collection Movie Auto-Detector** | `sakuramedia_judge_collecttion_movie` | No | Automatically flags omnibus/compilation releases as collection movies based on long runtime, catalog number patterns, and tags (never overrides manual toggles), keeping recommendations and smart lists clean |

---

## Recommended Setups

- **Full-Featured Local & 115 / Guangya Cloud Setup**: Install nothing extra—the 14 built-in plugins cover local storage plus 115 and Guangya Cloud drives, 9-source scraping (including offline R18.dev acceleration and standard/amateur/uncensored/FC2 coverage), rankings, and JavLibrary heat & reviews out of the box.
- **Translated Titles & Synopses + External Chinese Subtitles**: No legacy translation plugin needed—enable built-in **Movie title & summary translation** under **System Settings → Metadata sources** with an OpenAI-compatible API (Chat Completions or Responses), and install `SubtitleCat Chinese Subtitles` from the market.
- **Actor Measurements, Auto Collection Detection & JavDB Reviews**: Optionally add `Actor Metadata Enrichment`, `Collection Movie Auto-Detector`, or `JavDB Reviews` from the Plugin market.

After installing or editing a plugin, click the **test-tube icon** on its row—or run Component diagnostics in **Manage → System Overview**—to verify network access and parsing right away.

::: info Companion Docker services are not installed via the Plugin market
`Qdrant`, vision embedding services (`MobileCLIP` / `SigLIP2` / `JoyTag`), and `SakuraMedia Torznab Server` run as separate Docker containers; deploy them as shown in [10-Minute Setup & First Play](/guide/quick-start#optional-image-search). Want to build your own plugin? See the [Plugin Development Guide](/guide/plugin-development).
:::
