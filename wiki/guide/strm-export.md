---
outline: [2, 3]
---

# STRM Export

If you want to consume your SakuraMedia-scraped movie library in third-party media servers and players such as **Emby, Jellyfin, fnOS Video, Kodi, or Infuse**, enable **STRM export**. SakuraMedia incrementally writes `.strm` playback pointers, `movie.nfo`, artwork, and external subtitles, while proxying playback for all libraries (both local storage and cloud storage such as 115 / Guangyapan) through the SakuraMedia backend.

## Export directory and file layout

You configure the export path manually in **System Settings → STRM Export → Export root path** as an **absolute path inside the backend container** (empty by default; required when enabled).

- With the compose volume `./sakuramedia-data:/data` from [Quick start](/guide/quick-start), setting Export root path to `/data/strm` writes files to `./sakuramedia-data/strm` on the host.
- You can also mount a dedicated shared directory read-write in SakuraMedia and read-only in Emby / Jellyfin / fnOS Video.
- The export root path **cannot** overlap with managed asset directories (`/data/cache/assets`, `/data/media-clips`) or any local media library directory; the backend blocks overlapping paths when saving and before syncing.

Files are laid out as `<export_root>/<library_name>/<movie_number>/` (non-blacklisted movies with valid media only; regular videos are excluded):

```text
/data/strm/
├── .sakuramedia-export-state.json   # Incremental sync manifest (cleanup only touches tracked files)
└── LocalLibrary/
    └── ABC-123/
        ├── ABC-123.strm             # Single-line backend proxy URL with independent read-only signature
        ├── movie.nfo                # Kodi / Emby / Jellyfin compatible NFO
        ├── poster.jpg               # Vertical poster (prefers thin cover)
        ├── fanart.jpg               # Backdrop cover
        ├── thumb.jpg                # Landscape thumb
        ├── ABC-123.srt              # External subtitle (hard-linked when on the same volume)
        └── extrafanart/             # Optional: created only when "Export plot images" is enabled
```

## Configuring and triggering from the app

Open **System Settings → STRM Export** (available on both desktop and mobile):

1. Turn on **Enable STRM export**.
2. Set **Export root path** (e.g. `/data/strm`, an absolute container path).
3. Set **External Base URL** (e.g. `http://192.168.1.10:38000` or `https://media.example.com`) so media servers and players can reach SakuraMedia directly.
4. Choose **Media libraries** (defaults to all libraries, or pick one or more specific libraries).
5. Optionally enable **Export plot images (`extrafanart/`)** (off by default to avoid extra loose image files on HDDs).
6. Click **Save** (takes effect immediately without restarting the backend), then click **Sync now** to run the initial export. Afterward, the built-in **STRM export sync** task runs incrementally every 30 minutes by default (`scheduler.strm_export_sync_cron`, configurable under Advanced Settings or `config.toml`).

## Important restrictions for third-party media servers

::: warning Disable batch thumbnail extraction, forced scan probing, and online scrapers
When adding the exported directory to Emby, Jellyfin, fnOS Video, or similar media servers, configure the library with these three safeguards:

1. **Disable batch chapter / video preview thumbnail extraction (Trickplay / BIF)**: these tasks invoke FFmpeg to read full video streams across the library. For cloud-backed libraries such as 115, this creates heavy concurrent traffic and can trigger cloud rate limits or saturate bandwidth.
2. **Disable forced remote media probing (`ffprobe`) during library scans**: Emby and Jellyfin lazily probe `.strm` files on first playback by default. Do not enable forced full-library probing or bulk media-info extractors that fire large bursts of requests at 115 direct-link APIs.
3. **Disable third-party online metadata scrapers and prefer local NFO & artwork**: SakuraMedia already exports complete `movie.nfo`, covers, and actor avatar links; avoid redundant scraping or overwriting exported metadata.
:::

## Security and secret rotation

- Every `.strm` stream URL and actor avatar URL in `movie.nfo` uses an independent per-resource read-only HMAC signature isolated from account credentials, JWT tokens, and API keys; leaking one URL does not expose other media or management endpoints.
- If a link is leaked, click **Reset signing secret** under **System Settings → STRM Export → Signing secret & security**. Old URLs stop working immediately; run **Sync now** afterward to refresh `.strm` and `movie.nfo` files.
- Turning off **Enable STRM export** immediately disables all `/strm/*` proxy endpoints.
