---
title: Using SakuraMedia With Emby, Jellyfin, fnOS & Infuse
description: Already running Emby, Jellyfin, fnOS, or Infuse? Compare what each tool does best and run SakuraMedia side by side with zero conflict via Read-Only Scan Libraries and incremental STRM export.
outline: [2, 3]
---

# Using SakuraMedia With Emby, Jellyfin, fnOS & Infuse

A common first question from self-hosters is: **"I already use Emby, Jellyfin, fnOS, or Infuse—do I need to switch?"**

The short answer: **no, keep them.** General media servers excel at TV living-room apps and all-round movies/TV/music libraries. SakuraMedia is a specialized workbench built around **JAV / private video workflows**. You can run both side by side using **Read-Only Scan Libraries** and **incremental STRM export**.

---

## Role & Capability Comparison

| Area | Emby / Jellyfin / fnOS / Infuse | SakuraMedia |
| --- | --- | --- |
| **Core strength** | Living-room TV apps and general movie/TV/music catalogs | Purpose-built for catalog-numbered movies, actor tracking, and scene curation |
| **Discovery & subscriptions** | Usually requires separate scrapers, trackers, and download glue | Built-in Discover / Roam / Rankings, actor subscriptions, visual torrent selection policies with live preview, qBittorrent / 115 / Guangya offline download |
| **Metadata & NFO** | Relies mainly on external tools to pre-generate NFOs and artwork | Multi-source concurrent routing (including offline R18.dev dataset), per-field manual scrape preview, built-in OpenAI-compatible translation; also reads existing local NFOs |
| **Playback workflow** | Standard seek-bar scrubbing | Chronological **keyframe thumbnail timeline** beside the player (including across multi-video collections) to jump straight to the exact scene |
| **Long-term curation** | Favorites & playlists | Smart playlists + **Moments** (`B` hotkey) + standalone MP4 **Clips**; **orphan moments survive deleting the original video and auto-reattach if you re-download later** |
| **Frame search** | Not built in | Optional offline local vision model (MobileCLIP / SigLIP2 / JoyTag) + Qdrant for **image-to-frame and text-to-scene search** |
| **Local + cloud drives** | Usually needs external mounts or STRM scripts | Native Storage Connections for local disks + 115 / Guangya Cloud, plus lossless instant transfer from local to cloud |
| **Client platforms** | Mature TV ecosystem | Native Windows, macOS, Linux, Android, and iOS apps (no dedicated TV app) |

---

## Two Zero-Conflict Coexistence Setups

### Option A: You Already Have an Organized Library (MDCX / Javinizer / Emby)

Best if you want to keep your existing scraper, folder layout, and TV server untouched:

1. Leave your folders, NFOs, and Emby / Jellyfin / fnOS library exactly as they are;
2. Create a **Read-Only Scan Library** in SakuraMedia pointing at the same folders (see [Zero-Migration Guide for Existing Libraries](/guide/zero-migration-existing-library));
3. **Split the workflow**: watch on the TV with Emby / Jellyfin / Infuse; use SakuraMedia on desktop or mobile for thumbnail-timeline browsing, Moments/Clips curation, and visual scene search.

### Option B: Manage Everything in SakuraMedia, Export STRM to Your TV Server

Best if you want subscriptions, downloads, scraping, and 115 / Guangya storage unified in one place while keeping TV playback:

1. Let SakuraMedia handle tracking, downloads, scraping, and storage (managed or external scan);
2. Enable [STRM Export](/guide/strm-export) to incrementally generate `.strm`, `movie.nfo`, artwork, and subtitles;
3. Mount the STRM output directory **read-only** into Emby, Jellyfin, fnOS, Kodi, or Infuse.

::: warning Disable 3 Settings in Your TV Server Before Scanning STRM
To prevent bulk concurrent requests from triggering 115 / Guangya rate limits, turn off these three options when creating the library in Emby / Jellyfin / fnOS:
1. **Bulk chapter / trickplay thumbnail generation** during library scans;
2. **Forced bulk remote media probing (`ffprobe`)** during library scans;
3. **Online metadata scrapers** (use the exported `movie.nfo` and local artwork instead).
:::

---

## Who Gets the Most Out of SakuraMedia?

- Users with large local or 115 / Guangya libraries who want to **pick scenes visually from a timeline instead of blind scrubbing**;
- Users short on disk space who want to **delete multi-GB videos without losing favorite timestamps or highlight clips**;
- Existing Emby / Jellyfin / fnOS users tired of gluing separate scrapers, trackers, downloaders, and cloud tools together.

Not sure yet? Try the [Interactive Live Demo](https://tinypinglite.github.io/sakuramedia/demo/?lang=en) right in your browser with zero setup.
