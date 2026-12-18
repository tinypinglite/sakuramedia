<p align="center">
  <img src="./wiki/public/brand/sakuramedia-logo.png" alt="SakuraMedia logo" width="88" />
</p>
<h1 align="center">SakuraMedia</h1>

<p align="center">
  <strong>Self-hosted JAV &amp; NSFW private media workbench: turn local disks and 115 / Guangyapan cloud drives into a searchable, subscribable, frame-navigable multi-device library.</strong>
</p>
<p align="center">
  Docker backend + native Windows / macOS / Linux / Android / iOS clients · multi-source scraping, thumbnail timeline &amp; visual frame search · optional STRM export for Emby / Jellyfin / Infuse
</p>

<p align="center">
  <a href="https://tinypinglite.github.io/sakuramedia/demo/?lang=en"><strong>Try Live Demo</strong></a>
  ·
  <a href="https://github.com/tinypinglite/sakuramedia/releases/latest"><strong>Download Client</strong></a>
  ·
  <a href="https://tinypinglite.github.io/sakuramedia/guide/quick-start"><strong>10-Min Backend Setup</strong></a>
  ·
  <a href="https://tinypinglite.github.io/sakuramedia/"><strong>Read the Wiki</strong></a>
  ·
  <a href="https://tinypinglite.github.io/sakuramedia/videos/sakuramedia-demo-en.mp4"><strong>Watch 45s Demo</strong></a>
</p>

<p align="center">
  <a href="https://github.com/tinypinglite/sakuramedia/stargazers"><img src="https://img.shields.io/github/stars/tinypinglite/sakuramedia?style=flat-square" alt="GitHub stars" /></a>
  <a href="./LICENSE"><img src="https://img.shields.io/badge/license-PolyForm%20Noncommercial%201.0.0-blue?style=flat-square" alt="License" /></a>
</p>

<p align="center">
  <sub><strong>English</strong> · <a href="./README.md">简体中文</a></sub>
</p>

<p align="center">
  <img src="./wiki/public/images/readme-en/home-hero.jpg" alt="SakuraMedia desktop and mobile interface preview" width="1100" />
</p>

<p align="center">
  Raw files may come and go — the moments and clips that moved you should stay forever.<br />
  <a href="https://tinypinglite.github.io/sakuramedia/guide/collection-strategy"><strong>Why I built SakuraMedia →</strong></a>
  ·
  <a href="https://tinypinglite.github.io/sakuramedia/guide/zero-migration-existing-library"><strong>Zero-migration scan guide →</strong></a>
  ·
  <a href="https://tinypinglite.github.io/sakuramedia/guide/coexist-with-emby-jellyfin"><strong>Use with Emby / Jellyfin / fnOS →</strong></a>
</p>

## Why SakuraMedia

Instead of duct-taping CLI scrapers, download managers, and third-party media servers together, SakuraMedia unifies discovery, acquisition, frame-accurate playback, and personal curation:

### 1. Jump straight to the scenes you love — and keep what matters

- 🎬 **Thumbnail Timeline & Instant Shortcuts**: Every movie opens with a side-by-side keyframe timeline — click any frame to jump straight there, press `B` while watching to bookmark a **Moment**, or step frame-by-frame with `,` / `.`. Supports merged multi-part playback, split-AV fallback, external subtitles, variable speed, LAN **DLNA casting**, and launching external players (including VR players).
- ❤️ **Lists, Orphan Moments & Standalone Clips**: Organize titles with manual Lists or dynamic filter-driven **Smart Lists**, bookmark exact timestamps as **Moments**, or select a range on the timeline to cut a standalone MP4 **Clip**. **Even if you delete a 20 GB source file to free up disk space, your Moments survive as Orphan Moments with their frame snapshots intact — and automatically re-attach whenever you re-acquire the same movie number.**
- 🖼️ **Visual & Natural-Language Frame Search**: Optionally deploy a local vision model (`MobileCLIP` / `SigLIP2` / `JoyTag`, matched to ARM, iGPU, or NVIDIA GPU) + Qdrant to press `S` on any live video frame — or type a text description with `SigLIP2` — and search across indexed thumbnails, scene stills, and movie covers across your entire library.

### 2. Multi-source scraping, effortless discovery & rule-based acquisition

- 🔍 **9 Built-In Metadata Sources, Manual Scrape & Built-In Translation**: Ships with 9 metadata plugins (led by the offline local **R18.dev** SQLite dataset alongside JavBus, JavLibrary, DMM, AVMOO, JAV321, and 3 FC2 sources) with number routing, 6-slot field priority merging, single-source **Manual scrape** field diffing, and built-in OpenAI-compatible title & summary translation. Explore personalized **Today's Picks**, infinite **Roam**, and multi-source **Rankings**; subscribing to an actress tracks her catalog quietly without bulk auto-downloading.
- 🎯 **Visual Selection Policy & Live Dry-Run**: Configure size bounds, minimum seeders, required/excluded keyword groups, and preferred release tiers under `System Settings → Selection policy` — then test any movie number live against your indexers before saving. Subscribed movies download and import automatically on schedule.
- 📦 **Dual-Mode Libraries: Managed Import & Read-Only Scan**: Attach disks or cloud accounts via shared **Storage Connections** — use **Managed libraries** for auto-downloads, instant hardlink imports, and auto-tagging (`4K`, `Subtitled`, etc.), or mount existing folders and NFO trees in place with **Read-only Scan libraries** (with an Unmatched resolution workflow; deleting records never deletes source files).

### 3. Hybrid local + cloud storage & open ecosystem bridges

- ☁️ **All 3 Storage Providers Built In + Lossless Transfer**: Official Docker images bundle **Local Storage & qBittorrent**, **115 Cloud Drive**, and **Guangyapan Cloud** out of the box, sharing cloud sessions cleanly across multiple libraries. Running out of NAS space? Batch-migrate local managed movies to a 115 managed library via instant transfer while keeping media IDs, watch progress, thumbnails, and Moments intact.
- 📺 **PornBox for Regular Videos**: Manage non-JAV personal videos, recordings, and short clips in a dedicated space with custom collections and a stitched cross-episode thumbnail timeline during continuous playback.
- 🔗 **STRM Export & AI Agent Connect**: Export incremental `.strm` pointers + `movie.nfo` + artwork (with isolated read-only HMAC signatures) for **Emby, Jellyfin, fnOS, Kodi, and Infuse**; or connect AI coding/automation agents in one click via `System Settings → Connect an agent`.

---

## Interface Preview

> Shown with copyright-free photography and fictional movie metadata.

<p align="center">
  <img src="./wiki/public/images/readme-en/carousel.gif" alt="SakuraMedia interface carousel" width="900" />
</p>
<p align="center">
  <sub>System Overview / Discover &amp; Roam / Movie Details / Thumbnail Timeline / Clips / PornBox Collection Playback</sub>
</p>

<p align="center">
  <a href="https://tinypinglite.github.io/sakuramedia/videos/sakuramedia-demo-en.mp4"><strong>▶ Watch the full 45-second product tour</strong></a>
</p>

<details>
<summary><strong>More high-resolution screenshots</strong></summary>

<p align="center">
  <img src="./wiki/public/images/readme-en/desktop-overview.png" alt="System Overview" width="1100" />
</p>
<p align="center">
  <sub>System Overview: media assets, live work queue &amp; component diagnostics, watch trends, storage usage</sub>
</p>

<p align="center">
  <img src="./wiki/public/images/readme-en/desktop-discover.png" alt="Discover Hub" width="49%" />
  <img src="./wiki/public/images/readme-en/desktop-detail.png" alt="Movie Details" width="49%" />
</p>
<p align="center">
  <sub>Discover Hub (Featured / Roam / Rankings) · Movie Details (cast, scene stills, moments &amp; media versions)</sub>
</p>

<p align="center">
  <img src="./wiki/public/images/readme-en/desktop-mine.png" alt="Mine Hub" width="49%" />
  <img src="./wiki/public/images/readme-en/desktop-roam.png" alt="Discover Roam" width="49%" />
</p>
<p align="center">
  <sub>Mine Hub (Continue Watching / Recently Added / Recently Subscribed) · Discover · Roam masonry feed</sub>
</p>

<p align="center">
  <img src="./wiki/public/images/readme-en/desktop-player.png" alt="Player with thumbnail timeline" width="1100" />
</p>
<p align="center">
  <sub>Player &amp; keyframe timeline: click any frame to jump, bookmark moments, or search the current frame</sub>
</p>

<p align="center">
  <img src="./wiki/public/images/readme-en/thumbnail-menu.png" alt="Thumbnail context menu" width="1100" />
</p>
<p align="center">
  <sub>Thumbnail context menu: Similar images, Save locally, Add marker, Play from here</sub>
</p>

<p align="center">
  <img src="./wiki/public/images/readme-en/thumbnail-timeline.gif" alt="Thumbnail timeline scrolling" width="400" />
  <img src="./wiki/public/images/readme-en/clip-selection.png" alt="Selecting a clip range" width="400" />
</p>
<p align="center">
  <sub>Scrubbing the thumbnail strip / Selecting start &amp; end frames to cut a standalone MP4 clip</sub>
</p>

<p align="center">
  <img src="./wiki/public/images/readme-en/clips-page.png" alt="Clips and clip collections" width="1100" />
</p>
<p align="center">
  <sub>Clips: standalone video highlights organized into continuous-playback collections</sub>
</p>

<p align="center">
  <img src="./wiki/public/images/readme-en/pornbox-collection.png" alt="PornBox video collection" width="1100" />
</p>
<p align="center">
  <sub>PornBox regular video collections: custom ordering and one-click Play All</sub>
</p>

<p align="center">
  <img src="./wiki/public/images/readme-en/pornbox-timeline.png" alt="PornBox stitched timeline" width="420" />
</p>
<p align="center">
  <sub>PornBox collection playback: keyframes across episodes stitched into one timeline</sub>
</p>

<p align="center">
  <img src="./wiki/public/images/readme-en/desktop-image-search.png" alt="Visual and text frame search" width="1100" />
</p>
<p align="center">
  <sub>Visual &amp; text search across thumbnails, scene stills, and movie covers</sub>
</p>

<p align="center">
  <img src="./wiki/public/images/readme-en/mobile-home.png" alt="Mobile app" width="260" />
</p>
<p align="center">
  <sub>Native mobile app</sub>
</p>

</details>

---

## Storage & Download Combinations

A multi-bay NAS is optional — the backend runs on any Linux box, mini PC, or VPS capable of running Docker:

| Setup | Storage | Downloader | Best For |
| --- | --- | --- | --- |
| 💾 **Local Disk + qBittorrent** *(bundled)* | Local HDD / NAS pool | qBittorrent | NAS &amp; private-tracker users who want instant hardlinks, read-only NFO scan libraries, and LAN playback |
| ☁️ **115 Cloud Drive + Offline** *(bundled)* | 115 Cloud Drive | 115 offline download | Mini PC / VPS users saving local disk space, scanning cloud folders in place, or offloading local managed archives via instant transfer |
| ☁️ **Guangyapan + Cloud Add** *(bundled)* | Guangyapan Cloud | Magnet / torrent cloud add | Lightweight cloud storage, read-only scan mounting, and direct 302 streaming |

---

## Download & Quick Setup

> SakuraMedia uses a client-server architecture: deploy the backend on an always-on Docker host and connect with the native clients (client apps cannot run standalone without a backend).

1. **Deploy the backend**: Follow the **[10-Minute Setup & First Play](https://tinypinglite.github.io/sakuramedia/guide/quick-start)** guide using Docker Compose (official images are served from `ghcr.io` by default with a Docker Hub mirror, and ship with 14 core plugins pre-installed: Local / 115 / Guangyapan storage, 9 metadata sources including offline R18.dev, and ranking plugins).
2. **Install a client**: Grab the installer for your platform from [GitHub Releases](https://github.com/tinypinglite/sakuramedia/releases/latest) and sign in to your backend:

| Platform | Package | Notes |
| --- | --- | --- |
| **Windows** | `sakuramedia-windows-<version>-setup-unsigned.exe` | Unsigned installer; click `More info → Run anyway` if SmartScreen prompts |
| **macOS (Apple Silicon)** | `sakuramedia-macos-<version>-arm64.dmg` | For M-series Macs; fixed self-signed cert (not notarized) — allow under `Privacy & Security` |
| **macOS (Intel)** | `sakuramedia-macos-<version>-x86_64.dmg` | For Intel Macs; allow under `Privacy & Security` on first launch |
| **Linux (Beta)** | `sakuramedia-linux-<version>-x86_64.flatpak` | Requires Flatpak (`flatpak install --user <file>`); use manual credential login for cloud providers |
| **Android** | `sakuramedia-android-<version>-release-signed.apk` | Direct APK install |
| **iOS** | `sakuramedia-ios-<version>-sidestore-ready.ipa` | Requires iOS 15.0+; sideload via SideStore / AltStore or your own signing certificate |

> **About the Web edition**: The official backend image also bundles a Web edition on the same port, but it is **not recommended**—it is untested and comes with no guarantee of feature availability. Please install the native client for your platform above.

## Build from Source

The client is built with Flutter (development uses Flutter 3.47.9; CI release workflows pin 3.47.2). Run `flutter pub get` and `flutter gen-l10n`, execute `./scripts/test.sh` for the test suite, and build with `flutter build <platform>`. See `.github/workflows/release-*.yml` for packaging details.

## Who It's For

- **Great fit**: You run an always-on NAS (Synology, Unraid, fnOS, TrueNAS), mini PC, or Linux server with Docker and want a polished, purpose-built system for JAV/video discovery, scraping, downloading, frame-level playback, and curation — with native apps plus optional STRM export to home-theater players.
- **Not a fit**: You don't have an always-on host for Docker, or you expect a standalone streaming app with built-in content. **SakuraMedia is strictly self-hosted library software; it provides no media files, torrents, or pirate source sites.**

## Community & Contributing

- **Troubleshooting first step**: Run `Manage → System Overview → Component diagnostics` in the client to verify media library, metadata plugin, indexer, and vector service connectivity, and check the [Troubleshooting FAQ](https://tinypinglite.github.io/sakuramedia/faq).
- **Issues & Discussions**: Report bugs or feature requests on [GitHub Issues](https://github.com/tinypinglite/sakuramedia/issues) (include client/backend/plugin versions, reproduction steps, and sanitized logs; **never upload NSFW imagery or private data**), or join [Discussions](https://github.com/tinypinglite/sakuramedia/discussions).
- **Contribute**: [Star the repo ⭐](https://github.com/tinypinglite/sakuramedia/stargazers), improve the [Wiki](https://tinypinglite.github.io/sakuramedia/), open client PRs, or build plugins with the [Plugin Development Guide](https://tinypinglite.github.io/sakuramedia/guide/plugin-development) and publish to [sakuramedia-plugin-market](https://github.com/tinypinglite/sakuramedia-plugin-market). No donations needed — stars and contributions mean the most.

## Disclaimer & License

- This project is provided strictly for personal media management and technical research. It contains and distributes no media resources or download links.
- Users bear sole responsibility for how they deploy and use this software.
- Comply with all applicable laws and regulations in your jurisdiction; do not use this software where prohibited.
- Commercial use is strictly prohibited.
- License: [PolyForm Noncommercial 1.0.0](./LICENSE)

<h2 align="center">Star History</h2>

<p align="center">
  <a href="https://github.com/tinypinglite/sakuramedia/stargazers">
    <picture>
      <source media="(prefers-color-scheme: dark)" srcset="https://tinypinglite.github.io/sakuramedia/star-history-dark.svg" />
      <source media="(prefers-color-scheme: light)" srcset="https://tinypinglite.github.io/sakuramedia/star-history-light.svg" />
      <img alt="Star History Chart" src="https://tinypinglite.github.io/sakuramedia/star-history-light.svg" />
    </picture>
  </a>
</p>
