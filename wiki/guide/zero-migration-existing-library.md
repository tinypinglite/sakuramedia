---
title: Zero-Migration Guide for Existing Libraries (Local, 115 & Guangya)
description: Connect existing local disk, 115 Cloud, or Guangya Cloud video folders to SakuraMedia read-only in 5 minutes—no re-downloading, no moving files, no source deletion, with Kodi/Emby/Jellyfin/MDCX NFO support.
outline: [2, 3]
---

# Zero-Migration Guide for Existing Libraries

If you already have hundreds or thousands of videos sitting on local disks, 115 Cloud, or Guangya Cloud—even if they were organized years ago by MDCX, Javinizer, Emby, or Jellyfin—**you do not need to re-download, move files, or risk breaking your existing folder layout to try SakuraMedia**.

With **Scan Libraries (`external_scan`)** introduced in `v0.18.0`, you can index existing directories in strict **read-only** mode, keep your current player and folders untouched, and immediately try the keyframe thumbnail timeline, Moments/Clips curation, and visual frame search.

---

## Why Read-Only Scan Is Safe to Try First

- **Never touches source files**: Scanning never moves, renames, or edits files in your directories. Deleting a media record or removing the entire scan library in SakuraMedia **never deletes any original video or NFO file**.
- **Empty-root unmount protection**: If a scan root previously held `≥ 20` valid records and unexpectedly returns `0` videos (such as an unmounted NAS share or offline cloud mount), SakuraMedia refuses to mark your library invalid in bulk.
- **Move & rename relinking**: When you reorganize or rename files inside a scanned folder, SakuraMedia reconciles file IDs and hashes to preserve watch progress, moments, and metadata links wherever possible.
- **No duplicate downloads**: JAV titles matched via scan are automatically marked subscribed (in-library) and un-blacklisted, preventing future actor subscriptions from re-downloading titles you already own.

---

## 5-Minute Setup

Assuming your backend is running via the [10-Minute Setup & First Play](/guide/quick-start) guide:

### 1. Add a Storage Connection

Open **Manage → Settings → Storage Connections**:

- **Local disk**: Point directly to the existing mounted directory (no need to move files into a managed folder).
- **115 Cloud / Guangya Cloud**: Both storage plugins are bundled in the official Docker image. Sign in once and click **Test Connection**. Multiple scan and managed libraries can share the same connection without kicking each other out of session.

### 2. Create a Scan Library

Go to **Manage → Settings → Media Libraries** → add a library:

1. Select the storage connection you created;
2. Choose **Scan Library** (`external_scan`);
3. Choose the content type:
   - **JAV**: Extracts catalog numbers, reads local NFOs (on local disks) or scrapes online metadata, posters, actors, and stills;
   - **Regular Video**: No online scraping; preserves your original folder hierarchy with folder-collection view and continuous cross-episode thumbnail timeline playback.
4. Click **Select Folder** and attach one or more root directories.

### 3. Check Storage-Specific Scan Policies

| Storage Type | Recommended Interval | NFO & Local Sidecar Support |
| --- | --- | --- |
| **Local disk** | Default every `30` minutes | **Supported**: Prefers local `<filename>.nfo` / `movie.nfo` and `poster` / `fanart` / `thumb`, with optional `extrafanart` and subtitles; falls back to online scraping when missing and locks NFO-sourced metadata from being overwritten |
| **115 / Guangya Cloud** | Default every `1440` minutes (once daily; intervals below `60` min warn about rate-limit risk) | **Online scraping only**: Parses numbers from filenames and scrapes online to avoid high-concurrency sidecar reads triggering cloud rate limits |

### 4. Start Browsing

Open **Browse → Media Libraries** to watch scan progress and item counts. Matched titles appear immediately in your poster wall and player while thumbnail timelines queue in the background.

---

## Handling Unmatched Files

Videos with messy filenames, missing catalog numbers, incomplete NFOs, or temporary scrape errors are kept out of your clean catalog and routed to the library's **Unmatched** tab, where you can:

1. **Search & match**: Query local movies and enabled metadata plugins together and link with one click.
2. **Create manually**: Add custom catalog metadata for obscure or personal titles and link immediately.
3. **Retry scraping**: Retry one item or all items after fixing network/proxy settings.
4. **Ignore**: Hide items you do not want indexed (reversible at any time).

If you later rename files or drop an NFO file into the directory, the next scan automatically re-matches and promotes them into the library.

---

## Next Steps

- Already use Emby, Jellyfin, fnOS, or Infuse on your TV? Read [Using SakuraMedia With Emby, Jellyfin, fnOS & Infuse](/guide/coexist-with-emby-jellyfin).
- For complete technical rules on sidecars, NFO locking, and managed vs scan modes, see [Storage Connections & Scan Libraries](/manual/media-libraries).
- Want to click around first? Open the [Interactive Live Demo](https://tinypinglite.github.io/sakuramedia/demo/?lang=en).
