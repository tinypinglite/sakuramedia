---
outline: [2, 3]
description: "Deploy the SakuraMedia backend in 10 minutes with Docker Compose and PostgreSQL, sign in with a native client, import or scan your movies, and start watching."
---

# 10-Minute Setup & First Play

This guide takes the **shortest path to working playback**: spin up two lightweight containers (PostgreSQL + SakuraMedia backend), import movies you already have on disk, and start watching right away.

Once basic playback is working, add **[Automatic Downloads (qBittorrent + Indexers)](#optional-auto-download)**, **[Plugin Market Extensions (Subtitles, Actor Profiles & More)](/guide/plugins)**, or **[Visual Search (Qdrant + Vision Embedding)](#optional-image-search)** whenever you need them.

## Install a Client

Clients connect to your self-hosted SakuraMedia backend. Starting on desktop is recommended for initial library, downloader, and selection policy setup.

Visit the **[Download page](/download)** for the latest installers across Windows, macOS (Apple Silicon / Intel), Linux (Flatpak Beta), Android, and iOS, along with platform-specific first-launch notes.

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
    image: ghcr.io/tinypinglite/sakuramediabe:latest
    # Docker Hub mirror is also available:
    # image: tinyping/sakuramediabe:latest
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
    volumes:
      - ./sakuramedia-data:/data
      # Replace with the actual absolute host parent directory containing your movies and target library:
      - /mnt:/mnt
```

::: warning Three checks before starting
1. Replace the left side of `- /mnt:/mnt` with your real host media path (for example, `/volume1/video:/mnt` on Synology).
2. If you change `PUID` / `PGID` to a non-root user, verify that UID has read/write permissions on the mounted media directories.
3. The 9 built-in metadata plugins (**R18.dev / JavBus / JavLibrary / DMM / AVMOO / JAV321 / FC2 / FC2CMADB / FC2DB**) need the container to reach their upstream sites or mirrors (such as `pics.dmm.co.jp`, `www.javbus.com`, `avmoo.shop`, `jp.jav321.com`, `api.video.dmm.co.jp`; see FAQ for the full domain list). On first boot, **R18.dev** automatically downloads its ~80 MiB offline SQLite dataset in the background (with built-in GitHub mirror fallback) and safely skips until ready without blocking other sources. When setting `HTTP_PROXY` on the container, always add your LAN service IPs (such as qBittorrent and indexers) to `NO_PROXY` so local traffic is not routed through the proxy. See [Metadata Plugins, Network & Proxy FAQ](/faq#metadata-network-proxy) for troubleshooting.
:::

### 3. Start the Stack & Sign In

```bash
docker compose up -d
docker compose ps
```

Wait until `postgres` shows `healthy` and `sakuramedia` shows `running`, then open your client and connect:

- **Server URL**: `http://<your-server-ip>:38000` (you can switch between English and Chinese in the top-right corner of the sign-in screen)
- **Default username / password**: `account` / `account`

::: warning About the built-in Web edition
The official backend image also bundles a Web edition on the same port (`http://<your-server-ip>:38000`), but it is **not recommended**—it is untested, comes with no guarantee of feature availability, and lacks native decoding/features due to browser limits. Please install the native client for your platform.
:::

First things after signing in: go to **Manage → System Settings → Account security** to change the default username and password, then open **Manage → System Overview** and click **Start check** on the Component diagnostics bar to verify the built-in metadata sources pass in green.

---

## Step 2: Add a Storage Connection, Create a Library & Start Watching

The official backend image ships with **14 core plugins** pre-installed and enabled: **3 storage providers** (Local Storage & qBittorrent, 115 Cloud Drive, and Guangya Cloud Drive), **9 metadata sources** (R18.dev, JavBus, JavLibrary, DMM / FANZA, AVMOO, JAV321, FC2, FC2CMADB, and FC2DB, with R18.dev auto-promoted as the default primary offline source and JavLibrary auto-bound as the default stats & review source on first install), **JavDB Rankings**, and **More Movie Rankings**. You can connect local disks or 115 / Guangya Cloud drives, scrape across multiple sources, and create libraries right away with no extra plugin setup.

### 1. Review or Add a Storage Connection

Fresh installs automatically create a default **Local Storage** connection, so local-disk users can jump straight to Step 2. To connect 115 / Guangya Cloud drives or restrict the allowed local root path, open **Manage → System Settings → Storage Connections** (multiple libraries can reuse one cloud connection).

### 2. Create a Media Library (Managed or Scan Mode)

Switch to **Manage → System Settings → Media libraries**, click **Add library**, pick the storage connection you just created, and choose the mode that fits your workflow:

- **Option A: Managed library** *(recommended if you plan to use subscriptions & auto-downloads)*
  - **Media library path**: `/mnt/media` (managed directory for imported movies—do not manually modify files inside)
  - **Manual import root path**: `/mnt/av` (root folder browsable during manual Media Import)
- **Option B: Scan library** *(great if you already have organized folders or NFO files and want read-only mounting)*
  - Choose **JAV Movies** (or **Videos**), click **Add folder** to pick `/mnt/av` or another scan root, and optionally enable sidecar NFO & artwork reading. Open **Browse → Libraries** to scan and watch immediately without moving or ever deleting source files (see [Storage Connections & Scan Libraries](/manual/media-libraries)).

> Note: Downloaders and manual **Media Import** only target **Managed libraries**.

### 3. Import Existing Movies & Start Watching (Managed Library)

1. Go to **Manage → Media Management** and switch to the rightmost **Media Import** tab (on mobile, open the left drawer and tap **Resource import**).
2. Select **JAV Movies → New Import**, pick the media library you just created, and select folders or video files in the browser (**for your first run, pick a small folder of 2–3 movies to test the pipeline**).
3. Choose an import method and click **Start import**:

| Import Method | Behavior | Best For |
|---|---|---|
| **Keep source files (recommended)** | Uses **hardlinks** on the same mount point (instant, zero extra space, seeding-safe); falls back to copy across filesystems | Most NAS & PT seeding setups |
| **Delete source files after a successful import** | Copies into the managed library, verifies import success, then deletes the source file (move equivalent) | Cleaning up a staging folder and reclaiming space |
| **Import in place (no file copy)** | References the source file directly without copying or hardlinking; moving or renaming the source later marks the media invalid | Archives that are already organized and never moved |

4. Monitor live progress in **Manage → Task Center**. Imports automatically detect catalog numbers from filenames and scrape covers, actors, and plot images (for messy filenames that fail auto-detection, click **Match manually** on the failed item).
5. Once finished, open a movie's detail page and click **Play** to try native playback and the thumbnail timeline. Thumbnail generation triggers automatically right after import or scan completes (with a 30-minute fallback retry job).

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
| **No NVIDIA GPU (ARM / AMD / x86 CPU-only)**<br>Includes Raspberry Pi, ARM NAS, and older non-AVX x86 CPUs | `tinyping/mobileclip-embed-service:cpu` | Image search only | **Best default without an NVIDIA GPU**: lightweight JoyTag-distilled 768-dim model with solid CPU throughput even on single-core defaults for low-power hosts |
| **Intel iGPU** (Gen9+: HD 500/600, UHD, Iris Xe, N100/N150, Arc, etc.) | `tinyping/mobileclip-embed-service:intel` | Image search only | OpenVINO-accelerated lightweight model with low GPU load and fast speed; 12th Gen+ iGPUs seeking maximum visual similarity can also try `tinyping/joytag-embed-service:intel` |
| **Need text-to-frame search or keep existing setup** | `tinyping/siglip2-embed-service:{cpu,intel,cuda}` | Image + text search | The only model with a text tower for natural-language frame search; continue using the matching hardware variant if you need text search |
| **NVIDIA GPU** | `tinyping/joytag-embed-service:cuda` | Image search only | CUDA acceleration (e.g., ~23 img/s and ~1.1 GB peak VRAM on RTX A2000) with top 448×448 visual search accuracy; use `siglip2-embed-service:cuda` instead if you need text-to-frame search |

::: info Model capabilities & resource notes
- **Text-to-frame search (`Tt`)**: Only **`SigLIP2`** includes a text tower for natural-language scene search. **`MobileCLIP`** and **`JoyTag`** are image-only services (text search requests return HTTP `503`).
- **PyTorch-free, bundled weights & idle unload**: All three images bundle their model weights and inference runtime (no manual downloads or model mounts) and automatically unload the isolated inference worker after idle timeout (default `IDLE_UNLOAD_SECONDS=300`, dropping resident RAM to ~85–100 MB and CUDA VRAM to `0 MB`). Both `MobileCLIP` and `JoyTag` `:cpu` images default to single-core inference (`CPU_INFERENCE_THREADS=1`) so low-power NAS CPUs are never saturated.
:::

::: code-group

```yaml [No NVIDIA GPU / CPU (MobileCLIP CPU)]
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

```yaml [Intel iGPU (MobileCLIP Intel)]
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
    image: tinyping/mobileclip-embed-service:intel
    container_name: mobileclip-embed
    restart: unless-stopped
    devices:
      - /dev/dri:/dev/dri
    group_add:
      - "105"   # Run `getent group render` on the host and replace with your actual GID
    environment:
      CPU_CONCURRENCY: "1"
      IDLE_UNLOAD_SECONDS: "300"
```

```yaml [Text + Image / CPU (SigLIP2 CPU)]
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

```yaml [Text + Image / Intel iGPU (SigLIP2 Intel)]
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

- Explore the **14 built-in plugins (including 115 / Guangya Cloud, 9 metadata sources with offline R18.dev)**, multi-source merging, built-in title/summary translation, or optional **Chinese subtitles & actor profile enrichment**: read [Plugin Ecosystem & Guide](/guide/plugins)
- Learn everyday discovery, Roam, timeline playback, and smart organization: continue to the [User Guide](/manual/)
