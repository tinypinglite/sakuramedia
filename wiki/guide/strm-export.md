---
outline: [2, 3]
description: "Export incremental .strm, NFO, artwork, and subtitles with isolated read-only signatures for Emby, Jellyfin, fnOS, ZSpace, Kodi, and Infuse, or connect AI Agents."
---

# STRM Export & Agent Connect

SakuraMedia's five native clients give you a complete end-to-end experience on their own—while also offering two open bridges: incrementally export your curated local and cloud libraries to **Emby, Jellyfin, fnOS, Kodi, or Infuse** for living-room TV playback, or authorize a skill-capable **AI Agent** to help search and acquire titles.

---

## STRM Export: Connect TV Boxes & Third-Party Media Servers

When STRM export is enabled, the backend incrementally exports all unblocked JAV movies with valid media (**supporting both Managed and Scan libraries across local drives and 115 / Guangya Cloud**, excluding regular videos) into a standard folder tree. Streams are served through SakuraMedia's backend using an isolated read-only HMAC signature.

### Export Directory Layout

```text
/data/strm/
├── .sakuramedia-export-state.json   # Incremental state manifest (only cleans up stale files tracked here)
└── 115-cloud-library/
    └── SKR-042/
        ├── SKR-042.strm             # Single-line backend proxy playback URL (isolated read-only HMAC signature)
        ├── movie.nfo                # Metadata NFO (configurable: movie.nfo, matching .strm name, or both)
        ├── poster.jpg / fanart.jpg / thumb.jpg
        ├── SKR-042.srt              # Attached external subtitles (hardlinked on the same filesystem)
        └── extrafanart/             # Optional: generated when "Export plot images (extrafanart/)" is enabled
```

### Setup & Sync Steps

Open **Manage → System Settings → STRM export** on desktop (same entry in the mobile drawer):

1. Toggle on **Enable STRM export**.
2. **Export root path**: Enter an absolute container path (if you mounted `./sakuramedia-data:/data` per Quick Start, `/data/strm` maps to `./sakuramedia-data/strm` on the host; or mount a dedicated shared volume read-only into Emby. **Must not overlap with or contain your image cache, clips folder, or any local managed/scan library roots**).
3. **External Base URL**: Enter the address your TV app or third-party media server uses to reach SakuraMedia (e.g., `http://192.168.1.10:38000`).
4. Optionally choose specific media libraries, pick **NFO file naming** (`movie.nfo` by default; choose **Match .strm** or **Export both** for clients such as ZSpace that only read same-name NFO files), and toggle `extrafanart/` plot images (keep off by default on spinning HDDs to avoid excess tiny files).
5. Click **Save** (takes effect immediately without restart), then click **Sync now** for the initial export. Subsequent incremental syncs run automatically every day at `06:00`.

::: danger Disable these 3 settings in third-party media servers (prevent cloud rate-limits!)
When adding the exported directory to Emby, Jellyfin, or fnOS, **always disable** these three options and let the server read local NFO and artwork files instead:
1. **Disable batch video preview/chapter thumbnail generation (Trickplay / BIF) on library scan**;
2. **Disable forced batch remote media probing (`ffprobe`) during scans** (keep default on-demand probe at first playback);
3. **Disable online metadata scrapers** (so they don't overwrite exported NFO files or actor portraits).

Otherwise, scanning hundreds or thousands of `.strm` files will concurrently hammer playback streams—triggering 115 / Guangya Cloud anti-abuse blocks or saturating your home connection!
:::

### Isolated Signing Secret & Instant Revocation

Playback URLs inside `.strm` files and actor avatar URLs inside NFO files use a **dedicated read-only signing secret**, completely isolated from your login credentials, JWT secret, and API keys. If a link ever leaks, click **Reset signing secret** at the bottom of the page and run **Sync now** to invalidate every old URL immediately; turning off the master switch also disables all `/strm/*` endpoints at once.

---

## Connect an AI Agent: Let Assistants Find & Acquire Movies {#connect-ai-agent}

If you use Claude Code, Codex, OpenCode, or another agent that supports Skills, **Connect an agent** lets you grant scoped access to SakuraMedia safely:

1. First, go to **System Settings → Account security** and generate a dedicated **API key** for your agent (keys created in recent versions support secure in-session retrieval).
2. Open **System Settings → Connect an agent** (same entry in the mobile drawer) and select the official skills you want to install:
   - **`sakuramedia-acquire`**: Lets your agent search catalog numbers, find missing titles, subscribe, or submit downloads from natural-language requests;
   - **`sakuramedia-skill-builder`**: Helps you build new custom automation skills on top of the SakuraMedia API.
3. Choose the API key you just created and click **Copy connection details** in the bottom right. Paste the generated instructions straight into your agent—it will install the selected skills and configure `SAKURAMEDIA_BASE_URL` and `SAKURAMEDIA_API_KEY` automatically.
