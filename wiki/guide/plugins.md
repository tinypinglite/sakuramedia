---
outline: [2, 3]
---

# Plugin Ecosystem & Guide

SakuraMedia's storage backends, downloaders, metadata scrapers, rankings, subtitle fetchers, and automation rules all run as modular **backend plugins**. The current host contract is **Host API 18** (every plugin must declare `host_api_version: 18`).

## Built-In Plugins vs. Plugin Market

Official Docker images come with **5 essential plugins pre-installed and enabled**, giving you local library imports, metadata scraping, and rankings out of the box. Upgrading the backend image automatically updates these 5 bundled plugins while preserving your settings and plugin `data/` directories.

To add cloud drives, extra catalogs (FC2 / DMM), subtitle fetching, or synopsis translation, install plugins straight from the client:

1. On desktop, open **Manage → System Settings → Plugins → Plugin market** (on mobile, open the drawer, tap **Plugins**, and enter the market at the bottom).
2. Find a plugin and click **Install** (or **Update** when a newer release is available). In offline environments, upload a `.zip` package manually under the **Installed** tab.
3. After installing, updating, or changing plugin settings, click **Restart now** when prompted (or restart the `sakuramedia` container) to load the changes.

::: warning Security note for community plugins
Plugins execute inside the backend Python process. The Plugin market lists both official plugins and third-party plugins marked with a **Community** badge—review a community plugin's public repository and source trust before installing it.
:::

---

## Plugin Catalog Reference

### 1. Storage & Download Providers

After installing and enabling a storage provider, create a matching library under **System Settings → Media libraries**. For offline or automatic downloads, create a bound instance under **Download clients**.

| Plugin Name | Plugin ID | Built-In | Capabilities |
|---|---|---|---|
| **Local Storage & qBittorrent** | `sakuramedia_local_provider` | **Yes** | Mount local/NAS paths; hardlink, copy, or in-place import; qBittorrent downloads; proxy streaming; thumbnails, clips, and migration out to 115 |
| **115 Cloud Drive** | `sakuramedia_115_provider` | No | Browse & import 115 directories; 115 cloud offline downloads; 302 direct or proxy playback; thumbnails, clips, and instant-transfer migration target from local storage |
| **Guangya Cloud Drive** | `sakuramedia_guangyapan_provider` | No | Browse & import Guangya directories; magnet/torrent cloud downloads; 302 direct or proxy playback; thumbnails and clips |

### 2. Movie & Actor Metadata

When multiple metadata plugins are enabled, SakuraMedia queries them in the priority order configured under **System Settings → Metadata sources**, falling back down the list automatically. Stats and review sources are assigned separately on the same page.

| Plugin Name | Plugin ID | Built-In | Coverage & Notes |
|---|---|---|---|
| **JavBus Metadata** | `sakuramedia_javbus_metadata` | **Yes** | Default #1 source; provides title, release date, duration, studio, director, series, actors, tags, covers, and plot images; supports **subscribed actor movie sync** (no synopsis) |
| **AVMOO Metadata** | `sakuramedia_avmoo_metadata` | **Yes** | Default #2 source; same field coverage and also supports **subscribed actor movie sync** (no synopsis) |
| **DMM / FANZA Metadata** | `sakuramedia_dmm_metadata` | No | Official Japanese catalog source; includes full cast, covers, plot images, and **original Japanese synopses** (requires Japan-reachable network or proxy) |
| **JavLibrary Metadata** | `sakuramedia_javlibrary_metadata` | No | Scrapes base metadata from mirror sites and also serves as a **stats/heat** and **user review** provider (no synopsis or series) |
| **FC2 Metadata** | `sakuramedia_fc2_metadata` | No | Fetches title, synopsis, tags, cover, and sample stills directly from official FC2 product pages by FC2 ID (official pages do not list actors) |
| **FC2CMADB Metadata** | `sakuramedia_fc2cmadb_metadata` | No | Supplements FC2 titles, tags, and covers while filling in actor associations wherever available |
| **Actor Metadata Enrichment** | `sakuramedia_actor_metadata` | No | Enriches local actor profiles from JavBus with birthday, height, measurements, cup size, and birthplace (fills empty fields only—never overwrites manual edits) |
| **Movie Copy Scrape & Translate** | `sakuramedia_movie_scrape_translate` | No | Scrapes Japanese titles and synopses from DMM and translates them into natural Chinese via any OpenAI-compatible `chat_completions` LLM |

### 3. Rankings, Discovery & Reviews

| Plugin Name | Plugin ID | Built-In | Capabilities |
|---|---|---|---|
| **JavDB Rankings** | `sakuramedia_javdb_ranking` | **Yes** | Periodically syncs JavDB trending, top-rated, censored, uncensored, FC2, and TOP250 boards into **Discover → Rankings** |
| **More Movie Rankings** | `sakuramedia_more_rank_movies` | **Yes** | Syncs Minnano AV daily/weekly/monthly charts plus JavLibrary top-rated and most-wanted charts |
| **More Movie Discovery** | `sakuramedia_new_more_movies` | No | Adds extra external sources for discovering newly released titles |
| **JavDB Reviews** | `sakuramedia_javdb_comment` | No | Displays latest and top-voted JavDB user reviews on movie detail pages (requires a dedicated JavDB alt-account Cookie; mind anti-bot limits) |
| **JavRanking** *(Community)* | `sakuramedia_javranking` | No | Community-maintained third-party ranking feed |

### 4. Subtitles & Automation {#subtitles-automation}

| Plugin Name | Plugin ID | Built-In | Capabilities |
|---|---|---|---|
| **SubtitleCat Chinese Subtitles** | `sakuramedia_subtitlecat` | No | Fetches external `zh-CN` subtitles for imported movies—supports one-click manual fetch on detail pages and scheduled checks for subscribed movies |
| **Collection Movie Auto-Detector** | `sakuramedia_judge_collecttion_movie` | No | Automatically flags omnibus/compilation releases as collection movies based on long runtime, catalog number patterns, and tags (never overrides manual toggles), keeping recommendations and smart lists clean |

---

## Recommended Setups

- **Minimal Local Library**: Install nothing extra—the 5 built-in plugins cover everything out of the box.
- **Translated Synopses + External Chinese Subtitles**: Add `DMM / FANZA Metadata` (or `Movie Copy Scrape & Translate` with an LLM API key) plus `SubtitleCat Chinese Subtitles`.
- **Frequent FC2 Collector**: Add `FC2 Metadata` + `FC2CMADB Metadata` and rank them below your main sources in **Metadata sources**.
- **Community Heat & Reviews on Detail Pages**: Add `JavLibrary Metadata` (bind it as Stats/Review source at the bottom of **Metadata sources**) or `JavDB Reviews`.

After installing or editing a plugin, click the **test-tube icon** on its row—or run Component diagnostics in **Manage → System Overview**—to verify network access and parsing right away.

::: info Companion Docker services are not installed via the Plugin market
`Qdrant`, vision embedding services (`MobileCLIP` / `SigLIP2` / `JoyTag`), and `SakuraMedia Torznab Server` run as separate Docker containers; deploy them as shown in [10-Minute Setup & First Play](/guide/quick-start#optional-image-search). Want to build your own plugin? See the [Plugin Development Guide](/guide/plugin-development).
:::
