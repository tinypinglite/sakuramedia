---
outline: [2, 3]
---

# 10-Minute Setup & First Play

This guide takes the **shortest path to working playback**: spin up two lightweight containers (PostgreSQL + SakuraMedia backend), import movies you already have on disk, and start watching right away.

Once basic playback is working, add **[Automatic Downloads (qBittorrent + Indexers)](#optional-auto-download)**, **[115 / Guangya Cloud Plugins](/guide/plugins)**, or **[Visual Search (Qdrant + Vision Embedding)](#optional-image-search)** whenever you need them.

## Install a Client

Clients connect to your self-hosted SakuraMedia backend. Download a desktop installer first from [GitHub Releases](https://github.com/tinypinglite/sakuramedia/releases/latest) (initial setup is quickest on desktop):

| Platform | Package Name | Install Notes |
|---|---|---|
| **Windows** | `sakuramedia-windows-<version>-setup-unsigned.exe` | Unsigned build; if SmartScreen appears, click **More info → Run anyway** |
| **macOS (Apple Silicon)** | `sakuramedia-macos-<version>-arm64.dmg` | For M-series Macs; if macOS blocks the unnotarized app on first launch, allow it in **System Settings → Privacy & Security** |
| **macOS (Intel)** | `sakuramedia-macos-<version>-x86_64.dmg` | For Intel Macs; allow launch in **Privacy & Security** as above |
| **Linux (Beta)** | `sakuramedia-linux-<version>-x86_64.flatpak` | Requires Flatpak; install via `flatpak install --user <file>`. Embedded web login is not yet supported—use manual credentials for cloud drive libraries |
| **Android** | `sakuramedia-android-<version>-release-signed.apk` | Sideload the APK directly |
| **iOS** | `sakuramedia-ios-<version>-sidestore-ready.ipa` | Requires iOS 15.0+; sideload via SideStore, AltStore, or your own signing tool |

---

## Step 1: Deploy the Backend with Docker

### 1. Plan Your Host Directories

Prepare two locations: a **runtime data directory** (SSD recommended) and a **media parent directory** (large HDD / storage pool):

- **Runtime data directory** (e.g., `./sakuramedia-data`): stores the database, configuration, logs, thumbnail cache, standalone clips, and plugins—not your full-length movies.
- **Media parent directory** (assumed `/mnt` below): to enable **instant, zero-extra-space same-disk hardlinks** for both local imports and qBittorrent downloads, place your existing movie folder, SakuraMedia's managed library folder, and your downloader folder under **one shared mount point**:

```text
/mnt
├── av/          # Your existing movies folder (replace with your actual name)
├── media/       # New empty folder managed by SakuraMedia (do not modify files inside manually)
└── downloads/   # Optional: qBittorrent download folder
```

With one mount line `- /mnt:/mnt`, all three folders live on the same filesystem inside the container. Cloud-only users (115 / Guangya only) can run without mounting a local media disk at all.

### 2. Create `compose.yaml`

Create `compose.yaml` in the folder where you want `sakuramedia-data` to live:

```yaml
services:
  postgres:
    image: postgres:16-alpine
    container_name: sakuramedia-postgres
    restart: unless-stopped
    environment:
      POSTGRES_DB: sakuramedia
      POSTGRES_USER: sakuramedia
      POSTGRES_PASSWORD: sakuramedia
    volumes:
      - ./sakuramedia-data/postgres:/var/lib/postgresql/data
    healthcheck:
      test: ["CMD-SHELL", "pg_isready -U sakuramedia -d sakuramedia"]
      interval: 10s
      timeout: 5s
      retries: 10

  sakuramedia:
    image: tinyping/sakuramediabe:latest
    container_name: sakuramedia
    restart: unless-stopped
    depends_on:
      postgres:
        condition: service_healthy
    ports:
      - "38000:8000"   # Change the left host port 38000 if it conflicts
    environment:
      PUID: 0
      PGID: 0
      TZ: "Asia/Shanghai"
      # If the host cannot reach metadata sites or GFriends directly, uncomment below and set your LAN proxy:
      # HTTP_PROXY: "http://192.168.1.2:7890"
      # HTTPS_PROXY: "http://192.168.1.2:7890"
      # NO_PROXY: "localhost,127.0.0.1,postgres,qdrant,siglip2-embed,joytag-embed,mobileclip-embed"
      MALLOC_CONF: "thp:never,dirty_decay_ms:1000,muzzy_decay_ms:1000"
    volumes:
      - ./sakuramedia-data:/data
      # Replace with the actual absolute host parent directory containing your movies and target library:
      - /mnt:/mnt
```

::: warning Three checks before starting
1. Replace the left side of `- /mnt:/mnt` with your real host media path (for example, `/volume1/video:/mnt` on Synology).
2. If you change `PUID` / `PGID` to a non-root user, verify that UID has read/write permissions on the mounted media directories.
3. The built-in **JavBus** and **AVMOO** metadata plugins need the container to reach `www.javbus.com`, `avmoo.shop`, and `jp.netcdn.space`. When setting `HTTP_PROXY` on the container, always add your LAN service IPs (such as qBittorrent and indexers) to `NO_PROXY` so local traffic is not routed through the proxy. See [Metadata Plugins, Network & Proxy FAQ](/faq#metadata-network-proxy) for troubleshooting.
:::

### 3. Start the Stack & Sign In

```bash
docker compose up -d
docker compose ps
```

Wait until `postgres` shows `healthy` and `sakuramedia` shows `running`, then open your client and connect:

- **Server URL**: `http://<your-server-ip>:38000` (you can switch between English and Chinese in the top-right corner of the sign-in screen)
- **Default username / password**: `account` / `account`

First things after signing in: go to **Manage → System Settings → Account security** to change the default username and password, then open **Manage → System Overview** and click **Start check** on the Component diagnostics bar to verify the built-in metadata sources pass in green.

---

## Step 2: Create a Media Library & Import Your First Movies

The official backend image ships with 5 core plugins pre-installed and enabled: **Local Storage & qBittorrent**, **JavBus Metadata**, **AVMOO Metadata**, **JavDB Rankings**, and **More Movie Rankings**. You can create a library and import right away with no extra plugin setup.

### 1. Create a Media Library

Open **Manage → System Settings → Media libraries** in the desktop sidebar, click Add in the top-right corner, and choose **Local Storage & qBittorrent** as the storage provider:

<Screenshot src="/images/guide-en/media-library-form.png" alt="Create local media library form" caption="Enter the container-visible paths for your managed library directory and manual import root." />

| Field | Example (container path) | Purpose |
|---|---|---|
| **Media library path** | `/mnt/media` | Managed directory for imported movies (maintained automatically—do not manually add or edit files inside) |
| **Manual import root path** | `/mnt/av` | Source directory you can browse in the UI when importing existing files |

### 2. Import Existing Movies & Start Watching

1. Go to **Manage → Media Management** and switch to the rightmost **Media Import** tab (on mobile, open the left drawer and tap **Resource import**).
2. Select **JAV Movies → New Import**, pick the media library you just created, and select folders or video files in the browser (**for your first run, pick a small folder of 2–3 movies to test the pipeline**).
3. Choose an import method and click **Start import**:

| Import Method | Behavior | Best For |
|---|---|---|
| **Keep source files (recommended)** | Uses **hardlinks** on the same mount point (instant, zero extra space, seeding-safe); falls back to copy across filesystems | Most NAS & PT seeding setups |
| **Delete source files after a successful import** | Copies into the managed library, verifies import success, then deletes the source file (move equivalent) | Cleaning up a staging folder and reclaiming space |
| **Import in place (no file copy)** | References the source file directly without copying or hardlinking; moving or renaming the source later marks the media invalid | Archives that are already organized and never moved |

4. Monitor live progress in **Manage → Task Center**. Imports automatically detect catalog numbers from filenames and scrape covers, actors, and plot images (for messy filenames that fail auto-detection, click **Match manually** on the failed item).
5. Once finished, open a movie's detail page and click **Play** to try native playback and the thumbnail timeline. Thumbnails generate automatically every 30 minutes, or you can trigger **Media thumbnail generation** immediately from Task Center.

---

## Optional 1: Configure Automatic Downloads (qBittorrent + Indexers) {#optional-auto-download}

Want to click Subscribe on any movie in Discover and have SakuraMedia automatically find a torrent, send it to your downloader, and import it when finished? Add a **Download client** and a **Torznab indexer (Jackett / Prowlarr)**:

### 1. Align Download Path Mappings

Suppose your qBittorrent container mounts host `/mnt/downloads` to `/downloads`, while `sakuramedia` mounts host `/mnt` to `/mnt`. Both containers point to the exact same physical folder, seen as `/downloads` inside qBittorrent and `/mnt/downloads` inside SakuraMedia.

### 2. Add a Download Client

Open **Manage → System Settings → Download clients**, click Add, and bind it to the local media library you created:

<Screenshot src="/images/guide-en/download-client-form.png" alt="Add qBittorrent download client" caption="Configure the qBittorrent WebUI connection and download path mapping, then run a configuration test before saving." />

- **qBittorrent URL**: e.g., `http://192.168.1.10:8080`
- **Username / Password**: qBittorrent WebUI credentials
- **qBittorrent save root path**: `/downloads` (the path qBittorrent sees)
- **Backend download root path**: `/mnt/downloads` (the path `sakuramedia` sees for the same physical directory)

Click **Test configuration** in the bottom right to confirm connectivity and hardlink support, then save.

### 3. Add an Indexer & Bind the Download Client

Open **Manage → System Settings → Indexers** and click Add:

- **Resource URL (URL)**: Paste the full `Copy Torznab Feed` URL from Jackett, or the full RSS/Torznab endpoint URL from Prowlarr (**do not paste the dashboard homepage URL**).
- **API key**: Enter your Jackett API key (leave blank if your Prowlarr URL already includes `?apikey=...`).
- **Bound download client**: Select the qBittorrent client you just created (multiple clients can be bound; the first acts as default). Test connectivity, then save.

::: tip Fine-tune which releases get downloaded
The default selection policy targets releases between `1–40 GiB` with at least `1` seeder. Head to **System Settings → Selection policy** anytime to require keywords (e.g., `4K`, Chinese subtitles), exclude unwanted groups, set ranking weights, and preview live matches against any movie number—see [Discovery, Subscriptions & Auto-Download](/manual/subscriptions#selection-policy).
:::

---

## Optional 2: Enable Similar Movies & Visual Search (Qdrant + Vision Embedding) {#optional-image-search}

Core playback, thumbnail timelines, moments, and clips **do not** need vector services. Add `qdrant` and **one** vision embedding container matching your hardware below to `compose.yaml` only when you want **image-to-frame search, text-to-frame search**, or visually driven similar-movie recommendations.

### Recommended Model by Hardware

| Host Hardware | Recommended Image | Capabilities | Why This Choice |
| --- | --- | --- | --- |
| **ARM hosts** (Raspberry Pi, ARM NAS, Apple Silicon Docker, etc.) | `tinyping/mobileclip-embed-service:cpu` | Image search only | Ultra-lightweight (~362 MB image, ~263 MB peak RAM); runs smoothly even on low-power single-core CPUs (~13 img/s on 1 core) |
| **AMD CPU / CPU-only x86 hosts** (including older CPUs without AVX/AVX2) | `tinyping/siglip2-embed-service:cpu` | Image + text search | Balanced accuracy with natural-language text search and non-AVX CPU compatibility; choose `mobileclip-embed-service:cpu` if RAM is tight or you only need fast image-to-image search |
| **Intel iGPU below 12th Gen** (Gen9–Gen11: HD 500/600, UHD 600/630, etc.) | `tinyping/siglip2-embed-service:intel` | Image + text search | OpenVINO iGPU acceleration with fast throughput, text search support, and modest GPU load |
| **Intel 12th Gen+ iGPU** (UHD 730/770, Iris Xe, N100/N150, Arc, etc.) | `tinyping/joytag-embed-service:intel` | Image search only | High-resolution 448×448 model with the strongest visual similarity accuracy for live-action / portrait scenes, well matched to 12th Gen+ iGPUs |
| **NVIDIA GPU** | `tinyping/joytag-embed-service:cuda` | Image search only | CUDA acceleration (e.g., ~23 img/s and ~1.1 GB peak VRAM on RTX A2000) with top visual search accuracy; use `siglip2-embed-service:cuda` instead if you need text-to-frame search |

::: info Model capabilities & resource notes
- **Text-to-frame search (`Tt`)**: Only **`SigLIP2`** includes a text tower for natural-language scene search. **`MobileCLIP`** and **`JoyTag`** are image-only services (text search requests return HTTP `503`).
- **PyTorch-free, bundled weights & idle unload**: All three images bundle their model weights and inference runtime (no manual downloads or model mounts) and automatically unload the isolated inference worker after idle timeout (default `IDLE_UNLOAD_SECONDS=300`, dropping resident RAM to ~85–100 MB and CUDA VRAM to `0 MB`). Both `MobileCLIP` and `JoyTag` `:cpu` images default to single-core inference (`CPU_INFERENCE_THREADS=1`) so low-power NAS CPUs are never saturated.
:::

::: code-group

```yaml [ARM (MobileCLIP CPU)]
  qdrant:
    image: qdrant/qdrant:v1.20.2
    container_name: qdrant
    restart: unless-stopped
    environment:
      QDRANT__SERVICE__HTTP_PORT: "6333"
      QDRANT__LOG_LEVEL: "INFO"
    volumes:
      - ./sakuramedia-data/image-search-index:/qdrant/storage
    ulimits:
      nofile:
        soft: 65536
        hard: 65536

  mobileclip-embed:
    image: tinyping/mobileclip-embed-service:cpu
    container_name: mobileclip-embed
    restart: unless-stopped
    environment:
      CPU_CONCURRENCY: "1"
      CPU_INFERENCE_THREADS: "1"   # Defaults to single-core CPU inference; raise if you have spare cores
      IDLE_UNLOAD_SECONDS: "300"
```

```yaml [AMD / General CPU (SigLIP2 CPU)]
  qdrant:
    image: qdrant/qdrant:v1.20.2
    container_name: qdrant
    restart: unless-stopped
    environment:
      QDRANT__SERVICE__HTTP_PORT: "6333"
      QDRANT__LOG_LEVEL: "INFO"
    volumes:
      - ./sakuramedia-data/image-search-index:/qdrant/storage
    ulimits:
      nofile:
        soft: 65536
        hard: 65536

  siglip2-embed:
    image: tinyping/siglip2-embed-service:cpu
    container_name: siglip2-embed
    restart: unless-stopped
    environment:
      CPU_CONCURRENCY: "1"
      MALLOC_TRIM_THRESHOLD_: "131072"
      # Set to "false" on RAM-constrained hosts if you don't need text-to-frame search:
      TEXT_TOWER_ENABLED: "true"
```

```yaml [Intel <12th Gen iGPU (SigLIP2 Intel)]
  qdrant:
    image: qdrant/qdrant:v1.20.2
    container_name: qdrant
    restart: unless-stopped
    environment:
      QDRANT__SERVICE__HTTP_PORT: "6333"
      QDRANT__LOG_LEVEL: "INFO"
    volumes:
      - ./sakuramedia-data/image-search-index:/qdrant/storage
    ulimits:
      nofile:
        soft: 65536
        hard: 65536

  siglip2-embed:
    image: tinyping/siglip2-embed-service:intel
    container_name: siglip2-embed
    restart: unless-stopped
    devices:
      - /dev/dri:/dev/dri
    group_add:
      - "105"   # Run `getent group render` on the host and replace with your actual GID
    environment:
      CPU_CONCURRENCY: "1"
```

```yaml [Intel 12th Gen+ iGPU (JoyTag Intel)]
  qdrant:
    image: qdrant/qdrant:v1.20.2
    container_name: qdrant
    restart: unless-stopped
    environment:
      QDRANT__SERVICE__HTTP_PORT: "6333"
      QDRANT__LOG_LEVEL: "INFO"
    volumes:
      - ./sakuramedia-data/image-search-index:/qdrant/storage
    ulimits:
      nofile:
        soft: 65536
        hard: 65536

  joytag-embed:
    image: tinyping/joytag-embed-service:intel
    container_name: joytag-embed
    restart: unless-stopped
    devices:
      - /dev/dri:/dev/dri
    group_add:
      - "105"   # Run `getent group render` on the host and replace with your actual GID
    environment:
      CPU_CONCURRENCY: "1"
      IDLE_UNLOAD_SECONDS: "300"
```

```yaml [NVIDIA GPU (JoyTag CUDA)]
  qdrant:
    image: qdrant/qdrant:v1.20.2
    container_name: qdrant
    restart: unless-stopped
    environment:
      QDRANT__SERVICE__HTTP_PORT: "6333"
      QDRANT__LOG_LEVEL: "INFO"
    volumes:
      - ./sakuramedia-data/image-search-index:/qdrant/storage
    ulimits:
      nofile:
        soft: 65536
        hard: 65536

  joytag-embed:
    image: tinyping/joytag-embed-service:cuda
    container_name: joytag-embed
    restart: unless-stopped
    gpus: all   # Requires NVIDIA drivers and nvidia-container-toolkit on the host
    environment:
      CPU_CONCURRENCY: "1"
      IDLE_UNLOAD_SECONDS: "300"
```

:::

After starting the containers:

1. In the desktop client, open **Manage → System Settings → Advanced settings**, and under **Image search / similarity** enable both **Enable similar movies and vector service** and **Enable image and text search**:
   - On the same Compose network, keep `http://qdrant:6333` for Qdrant and set the embedding service URL to match your container: `http://mobileclip-embed:8080`, `http://siglip2-embed:8080` (default), or `http://joytag-embed:8080` (for remote hosts, expose ports and enter direct URLs).
2. Save and run `docker compose restart sakuramedia`. Every 5 minutes, the backend automatically encodes new thumbnails, plot images, and covers into Qdrant.

::: warning Switching models requires an index rebuild
`MobileCLIP`, `SigLIP2`, and `JoyTag` each use an incompatible embedding space. Whenever you switch models, restart the backend and open **Manage → System Settings → System maintenance** to click **Rebuild image search index** so existing vectors are cleared and regenerated.
:::

---

## Next Steps

- Connect **115 Cloud Drive, Guangya Cloud Drive, DMM, FC2, Chinese subtitles, or LLM synopsis translation**: read [Plugin Ecosystem & Guide](/guide/plugins)
- Learn everyday discovery, Roam, timeline playback, and smart organization: continue to the [User Guide](/manual/)
