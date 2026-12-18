---
outline: [2, 3]
description: "Why SakuraMedia unifies discovery, scraping, subscriptions, read-only scan libraries, keyframe thumbnail timelines, orphan moments, and frame search for NAS and cloud drive users."
---

# Why SakuraMedia

If you have built up a large library on a NAS or cloud drive, the friction probably feels familiar: running CLI scrapers to rename folders and write NFO files, babysitting qBittorrent and indexers across browser tabs, then opening a media server only to drag a progress bar through a two-hour video hunting for the few minutes you actually want to watch. And when your drive fills up, deleting the video wipes out every trace of why you liked it in the first place.

**SakuraMedia unifies discovery, subscriptions and downloads, frame-first playback, and lasting keepsakes into a single native workflow.** Run one Docker backend on your NAS or mini PC, pair it with native desktop and mobile clients, and everything works out of the box—no third-party scrapers or players required.

[▶ Watch the 45-second product tour](/#demo)

---

## Four Experiences You Won't Want to Give Up

### 1. Stop Scrubbing Blind: Jump Straight to Any Frame

Open any movie and the player lays out chronological keyframe thumbnails along the right side. Scan the visual flow at a glance, click any frame to jump directly to that second, or unlock auto-follow to browse upcoming scenes while the video keeps playing.

<Screenshot src="/images/readme-en/desktop-player.png" alt="SakuraMedia player and thumbnail timeline" caption="Immersive playback on the left, chronological keyframe timeline on the right—click any frame to seek instantly." />

### 2. Source Files Come and Go; Your Curation Stays Forever

Not every movie deserves dozens of gigabytes of permanent storage, yet the scene that caught your eye is worth keeping. SakuraMedia gives you three levels of curation:

| What you want to keep | Feature | What happens after you delete the video file |
| --- | --- | --- |
| **A whole movie or curated group** | **Lists / Smart Lists** | Movie number, artwork, and list membership remain intact; Smart Lists update dynamically by tags, resolution, year, and ratings |
| **A single standout frame** | **Moments** | Automatically preserved as an **orphan moment** with its screenshot, timestamp, and collection membership; re-downloading the same movie later reattaches it automatically |
| **A few minutes worth rewatching** | **Clips** | Select start and end frames on the timeline to cut a **standalone MP4 file**; group clips into collections for seamless continuous playback, completely decoupled from the source video |

<Screenshot src="/images/readme-en/clips-page.png" alt="SakuraMedia Clips page" caption="Cut your favorite few minutes into compact standalone MP4s and binge them continuously by collection." />

### 3. Mix Local Drives with 115 / Guangya Cloud, Dual Library Modes & Lossless Transfer

Underlying accounts and disks are attached via standalone **Storage Connections** (so multiple libraries can share a single cloud login without kicking each other out), with two library modes available:

- **Local NAS / High-Capacity Drives**: Official images ship with **Local Storage & qBittorrent** built in. **Managed libraries** use same-disk hardlinks for instant imports and uninterrupted PT seeding; if you already have organized folders or NFO files, create a **read-only Scan library** to index them in place without ever touching source files.
- **Cloud Drive Users**: Official images also ship with **115 Cloud Drive** and **Guangya Cloud Drive** built in—sign in once under **Storage Connections** to mount folders via read-only scan, import selectively, trigger cloud offline downloads, and stream via 302 direct links.
- **Hybrid Storage Migration**: Running low on local disk space or rebalancing cloud libraries? Batch-transfer managed media via instant hash transfer—supporting **Local → 115 / Guangya**, **same-cloud transfers (115 → 115, Guangya → Guangya)**, and **115 ↔ Guangya** for media migrated from local storage (managed libraries only)—swapping only the underlying storage reference while media IDs, watch progress, thumbnails, and moments carry over without a scratch.

### 4. Bring Thousands of Dormant Movies Back to Life

Once a library grows past a few hundred titles, great movies inevitably sit untouched on disk.

- **Discover · Roam**: Works out of the box with zero extra containers. SakuraMedia builds **Today's Picks** and an endless **Roam** discovery grid from your favorites, frequent tags, and top ratings—flip on **Playable only** whenever you want to rediscover movies already ready to play.
- **Visual & Text Frame Search** (optional local vision model `MobileCLIP` / `SigLIP2` / `JoyTag` + Qdrant, matched to your hardware): Press `S` during playback to capture the current frame—or type a plain-language description when using `SigLIP2`—to search across every indexed thumbnail, plot image, and cover in your library.

<Screenshot src="/images/readme-en/desktop-image-search.png" alt="SakuraMedia visual and text frame search" caption="Search across all indexed scenes in your library using a single frame or a short text description." />

---

## Core Concepts in One Minute

Keep two distinctions in mind before you start, and everything else clicks immediately:

### Movie Metadata vs. Playable Media

- **Movie Metadata**: Catalog number, title, cover art, actors, tags, and plot images. Online searches, rankings, and actor syncs store **metadata** so you can browse and curate freely at near-zero storage cost.
- **Playable Media**: Actual video files stored on your local drive or cloud drive. A movie becomes playable once at least one valid file appears in the media list at the bottom of its detail page. Multiple resolutions or multi-part segments can coexist under the same movie number.

<Screenshot src="/images/readme-en/desktop-detail.png" alt="SakuraMedia movie detail page" caption="Movie details bring together actors, plot images, moments, and every media version at the bottom—with one-click switching or merged playback." />

### Subscribing to an Actor vs. Subscribing to a Movie

- **Subscribe to an Actor = Track Her Catalog**: Each night, SakuraMedia fetches her new releases into **Discover → Subscribed Actor Movies**. **It never bulk-downloads hundreds of titles behind your back** or fills up your drives.
- **Subscribe to a Movie = Fetch & Import This Title**: Only when you subscribe to a specific movie does the backend query your indexers against your [Selection policy](/manual/subscriptions#selection-policy), submit downloads, and import finished files automatically. Importing existing files into a managed library or indexing them via an external scan library also automatically marks the movie as subscribed (and clears any block).

---

## System Architecture & Platforms

| Component | Overview |
| --- | --- |
| **Backend Server (Docker)** | Runs 24/7 on your NAS, mini PC, or Linux host with PostgreSQL, scheduled jobs, and storage/metadata plugins. **Clients require a running backend and cannot run standalone.** |
| **Five Native Clients** | Native installers for **Windows, macOS, Linux (Beta), Android, and iOS**, with built-in English and Chinese UI. Use desktop for initial setup, bulk maintenance, and timeline editing; use mobile for browsing, subscribing, immersive playback, and casting anywhere. |
| **Built-in Web Edition (Not Recommended)** | Bundled on the same port with the backend Docker image as a minimal fallback only. **Untested with no guarantee of feature availability**, and restricted by browsers (no external subtitles, DLNA casting, external players, full codec support, or direct plugin downloads). Please install the native client for your platform. |
| **Ecosystem Bridge (Optional)** | Want to watch on TV via Apple TV, Infuse, Emby, or fnOS? Enable [STRM export](/guide/strm-export) to incrementally generate `.strm` and NFO trees. Want an AI assistant to help track and acquire titles? Open [Connect an agent](/guide/strm-export#connect-ai-agent) in Settings to copy a ready-to-use skill bundle. |

## Where to Start?

1. **Haven't deployed the server yet?** Follow **[10-Minute Setup & First Play](/guide/quick-start)** to spin up a minimal Docker stack and set up your first storage connection and library.
2. **Exploring the 14 built-in plugins (including 115 / Guangya Cloud, 9 metadata sources with offline R18.dev), built-in translation, or Chinese subtitles?** See the **[Plugin Ecosystem & Guide](/guide/plugins)**.
3. **Already have organized folders or NFO files to mount read-only?** Read **[Storage Connections & Scan Libraries](/manual/media-libraries)**.
4. **Server is up and running?** Jump into the **[User Guide](/manual/)** to master daily workflows.
