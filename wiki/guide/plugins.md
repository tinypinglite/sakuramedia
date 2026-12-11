---
outline: [2, 3]
---

# Plugin Ecosystem & Guide

SakuraMedia's storage backends, downloaders, metadata scrapers, rankings, subtitle fetchers, and automation rules all run as modular **backend plugins**. The current host contract is **Host API 19** (compatible with **18–19**; plugins using newer capabilities declare `19`).

## Built-In Plugins vs. Plugin Market

Official Docker images come with **9 essential plugins pre-installed and enabled** (Local Storage & qBittorrent, 6 metadata sources, and 2 ranking plugins), giving you local library imports, multi-source metadata scraping, rankings, and JavLibrary stats/reviews out of the box. Upgrading the backend image automatically updates these 9 bundled plugins while preserving your settings and plugin `data/` directories.

To add cloud drives, actor profile enrichment, subtitle fetching, or extra ranking feeds, install plugins straight from the client:

1. On desktop, open **Manage → System Settings → Plugins → Plugin market** (on mobile, open the drawer, tap **Plugins**, and enter the market at the bottom).
2. Find a plugin and click **Install** (or **Update** when a newer release is available). In offline environments, upload a `.zip` package manually under the **Installed** tab.
3. After installing, updating, or changing plugin settings, click **Restart now** when prompted (or restart the `sakuramedia` container) to load the changes.

::: warning Security note for community plugins
Plugins execute inside the backend Python process. The Plugin market lists both official plugins and third-party plugins marked with a **Community** badge—review a community plugin's public repository and source trust before installing it.
:::

---

## Plugin Catalog Reference

### 1. Storage & Download Providers

After installing and enabling a storage provider, add an account or disk under **System Settings → Storage Connections**, then create **Managed** or **Scan** libraries under **Media libraries**. For offline or automatic downloads, create a downloader bound to a managed library under **Download clients**.

| Plugin Name | Plugin ID | Built-In | Capabilities |
|---|---|---|---|
| **Local Storage & qBittorrent** | `sakuramedia_local_provider` | **Yes** | Mount local/NAS paths; hardlink, copy, or in-place import; external read-only scan (with NFO & sidecar images/subtitles); qBittorrent downloads; proxy streaming; thumbnails, clips, and migration out to 115 |
| **115 Cloud Drive** | `sakuramedia_115_provider` | No | Shared storage connection (no session conflicts); browse/import & external read-only scan (online scraping); 115 cloud offline downloads (quota-cooldown aware); 302 direct or proxy playback; thumbnails, clips, and instant-transfer target from local storage |
| **Guangya Cloud Drive** | `sakuramedia_guangyapan_provider` | No | Shared storage connection; browse/import & external read-only scan (online scraping); magnet/torrent cloud downloads; 302 direct or proxy playback; thumbnails and clips |

### 2. Movie & Actor Metadata

When multiple metadata plugins are enabled, SakuraMedia first **routes** each movie number to matching plugins by number kind and prefix (for example, `FC2-*` routes exclusively to FC2 / FC2CMADB), then fetches concurrently and **merges fields across sources** using the global order and **6-slot field priority sources** (Base info, Title, Summary, Cover & plot images, Actors, Tags) under **System Settings → Metadata sources**. The same page also provides **built-in movie title & summary translation** (any OpenAI-compatible API, supporting nightly batch runs and one-click manual translation on movie detail pages) and stats/review source bindings (fresh images automatically bind built-in `JavLibrary Metadata` on first boot).

| Plugin Name | Plugin ID | Built-In | Coverage & Notes |
|---|---|---|---|
| **JavBus Metadata** | `sakuramedia_javbus_metadata` | **Yes** | Default #1 source; covers standard and uncensored numbers (excludes `FC2-*`), provides base info, cast, tags, covers, and plot images, and supports **subscribed actor movie sync** (no synopsis) |
| **JavLibrary Metadata** | `sakuramedia_javlibrary_metadata` | **Yes** | Default #2 source; covers standard numbers and also serves as the default **stats/heat** and **user review** provider (auto-bound on first install; no synopsis or series) |
| **DMM / FANZA Metadata** | `sakuramedia_dmm_metadata` | **Yes** | Default #3 source; official Japanese catalog for standard releases with full fields and **original Japanese synopses** (requires Japan-reachable network or proxy; automatically merges synopses alongside higher-ranked sources) |
| **AVMOO Metadata** | `sakuramedia_avmoo_metadata` | **Yes** | Default #4 source; covers standard releases and also supports **subscribed actor movie sync** (no synopsis) |
| **FC2 Metadata** | `sakuramedia_fc2_metadata` | **Yes** | Default #5 source; routed to FC2 numbers only; fetches title, Japanese synopsis, tags, cover, and sample stills from official FC2 pages (official pages do not list actors) |
| **FC2CMADB Metadata** | `sakuramedia_fc2cmadb_metadata` | **Yes** | Default #6 source; routed to FC2 numbers only; runs alongside FC2 Metadata to fill in actor associations, tags, and covers |
| **Actor Metadata Enrichment** | `sakuramedia_actor_metadata` | No | Enriches local actor profiles from JavBus with birthday, height, measurements, cup size, and birthplace (fills empty fields only—never overwrites manual edits) |

### 3. Rankings, Discovery & Reviews

| Plugin Name | Plugin ID | Built-In | Capabilities |
|---|---|---|---|
| **JavDB Rankings** | `sakuramedia_javdb_ranking` | **Yes** | Periodically syncs JavDB trending, top-rated, censored, uncensored, FC2, and TOP250 boards into **Discover → Rankings** |
| **More Movie Rankings** | `sakuramedia_more_rank_movies` | **Yes** | Syncs Minnano AV daily/weekly/monthly charts plus JavLibrary top-rated and most-wanted charts |
| **More Movie Discovery** | `sakuramedia_new_more_movies` | No | Adds extra external sources for discovering newly released titles |
| **JavDB Reviews** *(Temporarily Unavailable)* | `sakuramedia_javdb_comment` | No | Fetches JavDB user reviews by movie number; **currently unavailable due to broken site login**—use the built-in `JavLibrary Metadata` plugin as your review source instead (source remains public for reference) |
| **JavRanking** *(Community)* | `sakuramedia_javranking` | No | Community-maintained third-party ranking feed |

### 4. Subtitles & Automation {#subtitles-automation}

| Plugin Name | Plugin ID | Built-In | Capabilities |
|---|---|---|---|
| **SubtitleCat Chinese Subtitles** | `sakuramedia_subtitlecat` | No | Fetches external `zh-CN` subtitles for imported movies—supports one-click manual fetch on detail pages and scheduled checks for subscribed movies |
| **Collection Movie Auto-Detector** | `sakuramedia_judge_collecttion_movie` | No | Automatically flags omnibus/compilation releases as collection movies based on long runtime, catalog number patterns, and tags (never overrides manual toggles), keeping recommendations and smart lists clean |

---

## Recommended Setups

- **Full-Featured Local Library**: Install nothing extra—the 9 built-in plugins cover local imports, multi-source standard & FC2 scraping, rankings, and JavLibrary heat & reviews out of the box.
- **Translated Titles & Synopses + External Chinese Subtitles**: No translation plugin needed—enable built-in **Movie title & summary translation** under **System Settings → Metadata sources** with an OpenAI-compatible API (Chat Completions or Responses), and install `SubtitleCat Chinese Subtitles` from the market.
- **115 / Guangya Cloud Users**: Install `115 Cloud Drive` or `Guangya Cloud Drive` from the market, sign in once under **Storage Connections**, and create managed or read-only scan libraries.
- **Actor Measurements & Auto Collection Detection**: Optionally add `Actor Metadata Enrichment` and `Collection Movie Auto-Detector`.

After installing or editing a plugin, click the **test-tube icon** on its row—or run Component diagnostics in **Manage → System Overview**—to verify network access and parsing right away.

::: info Companion Docker services are not installed via the Plugin market
`Qdrant`, vision embedding services (`MobileCLIP` / `SigLIP2` / `JoyTag`), and `SakuraMedia Torznab Server` run as separate Docker containers; deploy them as shown in [10-Minute Setup & First Play](/guide/quick-start#optional-image-search). Want to build your own plugin? See the [Plugin Development Guide](/guide/plugin-development).
:::
