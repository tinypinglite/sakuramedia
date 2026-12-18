---
outline: [2, 3]
description: "Troubleshooting FAQ for SakuraMedia: metadata plugins and proxies, R18.dev sync, read-only scan libraries, unmatched files, playback, orphan moments, visual search, telemetry, and STRM export."
---

# Troubleshooting FAQ

Whenever something goes wrong, **start by opening Manage → System Overview on desktop (or System Overview in the mobile drawer) and clicking Start check on Component diagnostics**—it tests media libraries, metadata sources, indexers, and vector services directly from inside the backend container.

---

## Metadata Plugins, Network & Proxy {#metadata-network-proxy}

### Why can't I find catalog numbers, why does import scraping fail, or why are covers / actor portraits blank?

Each metadata plugin requires the `sakuramedia` container itself to resolve and reach its upstream domains (**working in your host browser does not mean it works inside Docker**, and host system proxies are not inherited automatically):

- **Built-in metadata sources (9 plugins)**:
  - R18.dev: downloads its weekly offline SQLite snapshot from GitHub Releases (auto-falls back to built-in `gh-proxy` mirrors, or configure `mirror_url_prefix`), and fetches covers/stills on demand from `pics.dmm.co.jp`
  - JavBus / AVMOO: `www.javbus.com`, `avmoo.shop`, `jp.netcdn.space`
  - JavLibrary: mirror domain configurable in plugin settings (default `www.f101w.com`)
  - DMM / FANZA: `api.video.dmm.co.jp`, `video.dmm.co.jp`, `awsimgsrc.dmm.co.jp`, `pics.dmm.co.jp` (requires Japan-reachable network or proxy)
  - JAV321: `jp.jav321.com`, `www.jav321.com`, `image.jav321.com`, `pics.dmm.co.jp`
  - FC2 / FC2CMADB / FC2DB: `adult.contents.fc2.com`, `storage*.contents.fc2.com`, `contents-thumbnail*.fc2.com`, `fc2cmadb.com`, `fc2db.net`, `img.fc2db.net`
- **GFriends actor portraits**: `cdn.jsdelivr.net`

**Three-step checklist:**

1. Check **System Overview → Component diagnostics**: **No data** means the network connection succeeded and the test movie simply isn't listed on that site; **Failed** indicates a network, DNS, or anti-bot block.
2. If you run a sidecar router or transparent proxy on your LAN, configure domain routing at the router level first.
3. To configure a proxy directly on the container, set a **LAN proxy IP reachable from inside Docker** under `sakuramedia.environment` in `compose.yaml` (never `127.0.0.1`), and **add every local service hostname or IP to `NO_PROXY`**:

```yaml
HTTP_PROXY: "http://192.168.1.2:7890"
HTTPS_PROXY: "http://192.168.1.2:7890"
NO_PROXY: "localhost,127.0.0.1,postgres,qdrant,siglip2-embed,joytag-embed,mobileclip-embed,192.168.1.10"
```

> Note: Connections to `Qdrant` and vision embedding services (`siglip2-embed` / `joytag-embed` / `mobileclip-embed`) always bypass `HTTP_PROXY` in code. However, qBittorrent, Jackett/Prowlarr, 115, and Guangya traffic will respect the container proxy—make sure they are excluded via `NO_PROXY` or direct rules in your proxy.

### Does a slow or unfinished first-boot sync for R18.dev's offline dataset block scraping?

**No.** When a fresh deployment detects that `r18dev.sqlite3` is missing, the backend automatically schedules a background sync (~80 MiB archive from GitHub Releases, with built-in `gh-proxy` mirror fallback). Until that finishes, R18.dev safely skips lookups and actor syncs so JavBus, JavLibrary, DMM, and other enabled sources handle requests normally. If downloads are slow on your network, set a custom `mirror_url_prefix` under **System Settings → Plugins → R18.dev** and trigger the sync job manually in **Task Center**.

---

## Search, Discovery & Subscriptions

### Why is searching a movie number blank right after deployment?

When your local catalog is empty (0 movies), search automatically falls back to online metadata lookup and imports the result. Once your library has movies, search queries your local database first—click **Fetch from external sources** on the empty state or toggle the **globe icon (online search)** on the right side of the search bar to search externally. If online search still returns nothing, run **Component diagnostics** under **System Overview** to check metadata plugin connectivity.

### Why is "Subscribed Actor Movies" empty, or why didn't her movies auto-download?

1. Subscribing to an actor immediately queues a background incremental sync for her recent catalog (and the nightly `02:00` job keeps tracking new releases). Give it a few seconds and refresh, or check progress in **Task Center**.
2. **Subscribing to an actor only syncs her release catalog; it never auto-downloads her movies.** Click the subscribe button on the bottom-right corner of any specific movie you want to acquire.

### Why don't I see heat, watcher counts, or user reviews on movie detail pages?

Fresh deployments of the official image automatically bind the built-in `JavLibrary` plugin as both **Stats source** and **Review source** on first install. If you upgraded from an earlier version or cleared the binding manually, open **System Settings → Metadata sources**, select `JavLibrary` at the bottom, and restart the backend—the corresponding sections will appear automatically. If you prefer JavDB reviews, you can also install the optional `JavDB Reviews` plugin from the Plugin market (requires a JavDB account; login captchas are solved locally) and select it there.

### Why is a subscribed movie doing nothing, or stuck in "No source yet" / "Abandoned"?

Automatic downloads require all three: **a reachable indexer + a bound download client + at least one candidate passing your Selection policy**.

- Fastest way to diagnose: open **System Settings → Selection policy**, enter that movie number in the live preview box at the bottom, and run a dry-run—it shows immediately whether the indexer returned results and which exact rule (size bounds, required terms, seeder count) rejected each candidate.
- If a cloud download client shows **Quota cooldown**, its daily/monthly cloud offline quota was hit (`quota_exceeded`); auto-download will skip or pause that client gracefully until quota resets.
- Older movies released more than 90 days ago move to **Abandoned** after 3 fruitless rounds; click **Reset lookup** in **Subscription Management** to queue another round.

---

## Storage Connections, Scan Libraries & Import {#playback-decoding}

### Why do I need a Storage Connection before creating a Media Library?

Fresh installs ship with a default **Local Storage** connection already created, so local-disk users can create a library immediately. Extracting account credentials into **Storage Connections** allows multiple libraries (such as a JAV scan library, a Videos scan library, and a Managed library) to share one 115 or Guangya login session without kicking each other offline.

### Does deleting media or a Scan Library delete files on disk or cloud drives?

**Never.** External scan libraries are strictly read-only—deleting individual items or purging a scan library removes index records from SakuraMedia's database only and never deletes original files. In addition, if a scan root with `≥ 20` valid records suddenly returns `0` videos (for example, an unmounted NAS share), the empty-root guard refuses to mark existing records invalid.

### Why don't 115 / Guangya scan libraries show NFO or sidecar options?

To prevent small-file reads (`.nfo`, artwork, subtitles) from triggering cloud drive rate limits, sidecar reading is enabled only on providers that support it (such as local storage). Cloud scan libraries extract catalog numbers from filenames and scrape metadata online.

### How do I handle "Unmatched" files in a Scan Library?

Videos with messy filenames, missing catalog numbers, incomplete NFOs, or temporary scrape errors are kept out of your clean catalog and routed to the library's **Unmatched** tab:
1. **Filename or transient scrape failure**: Rename the file or add a matching NFO so the next scan automatically re-matches it; if a proxy or network blip caused the failure, click Retry (single or Retry all).
2. **Missing from online sources**: Use **Search & match** across local movies and enabled metadata plugins, or **Create manually** to add custom metadata and link it.
3. **Misc videos you do not want indexed**: Move them to **Ignored** (reversible anytime) to keep the unmatched badge clean.

See [Zero-Migration Guide for Existing Libraries](/guide/zero-migration-existing-library) and [Storage Connections & Scan Libraries](/manual/media-libraries) for full details.

### Why were some videos skipped as "too small" during import?

To avoid importing short trailers and sample clips as full movies, SakuraMedia skips files smaller than `256 MiB` by default. To import shorter videos, lower `[media].allowed_min_video_file_size` in **Advanced settings** or `config.toml`.

### How do I troubleshoot stuttering, black screens, or missing audio during playback?

SakuraMedia uses **signed direct streaming from the backend + native hardware decoding on the client** with no real-time transcoding:

1. If cloud drive 302 direct links are throttled or blocked by your ISP or client network, configure **System Settings → Client proxy** or switch the library / external player to proxy streaming mode.
2. For poorly muxed files with bad audio/video interleaving, the player prompts to switch to compatible demuxed playback or muted fallback; on desktop and Android you can also hand playback off to IINA, PotPlayer, or MPV in one click.

### Why do some videos fail to play in the Web edition, or why are external subtitles, casting, and online plugin downloads missing?

Although the backend image bundles a Web edition on the same port, it is **not recommended**—it is untested and comes with no guarantee of feature availability. Due to browser sandbox and codec limits, it also lacks external subtitles, DLNA casting, external player handoff, some video codecs/containers, and direct plugin downloads. Please install the native client for your platform from the [Download page](/download). To override the static directory, see [`SAKURAMEDIA_WEB_DIR` in Configuration](/guide/config#environment-variables).

---

## Moments, Clips & Video Collections {#clips-collections}

### Will I lose my Moments if I delete the original video file?

**No!** SakuraMedia protects your moments through both version upgrades and full deletions:

- If another valid media version exists for the same movie number, deleting the old version automatically migrates your watch progress and all moments to the best remaining media.
- If you delete every media file for that movie, your moments become **orphan moments**, keeping their screenshots, timestamps, and collection memberships intact. Whenever you re-download or re-import that movie later, once thumbnails finish generating, the **Orphan moment claim** job (daily at `04:30`, or runnable manually) automatically reattaches them.

### Where are standalone clips stored, and why does a very long clip fail?

Clips are saved as standalone `.mp4` files inside `/data/media-clips` (`./sakuramedia-data/media-clips` on the host) and continue playing even if you delete the source movie. Single clips default to a `900-second` (15-minute) cap; raise `media_clip_max_duration_seconds` in `config.toml` if you need longer cuts.

---

## Account, STRM & Visual Search

### What if I forget my login username or password?

Run one command on the host to reset your credentials interactively:

```bash
docker exec -it --user app -w /app sakuramedia python -m src.start.commands reset-account
```

### Why does visual search return `502` / `503` or find no results?

1. Confirm both `qdrant` and your vision embedding container (`mobileclip-embed`, `siglip2-embed`, or `joytag-embed`) are running, both toggles are enabled under **System Settings → Advanced settings**, the embedding URL matches the container name, and you restarted the backend after saving.
2. Newly imported movies need **Media thumbnail generation** followed by **Image search index build** before they become searchable. If you run the image-only `MobileCLIP` or `JoyTag` containers—or set `TEXT_TOWER_ENABLED="false"` on `SigLIP2`—image-to-image search works normally while text-to-frame search returns `503`.
3. If you switched to a different embedding model, visual search pauses automatically until you click **Rebuild image search index** under **System Settings → System maintenance**.

### How do I disable anonymous telemetry?

Add `SAKURAMEDIA_TELEMETRY_ENABLED: "false"` under `sakuramedia.environment` in `compose.yaml` and restart the container.

### What settings MUST be disabled when mounting STRM exports in Emby / Jellyfin / fnOS?

Always **disable** batch preview/chapter thumbnail generation (Trickplay / BIF), forced batch `ffprobe` scanning, and online metadata scrapers when creating the library—otherwise concurrent stream probing across hundreds of `.strm` files will trigger 115 / Guangya Cloud rate-limit blocks. See [STRM Export & Agent Connect](/guide/strm-export) for full details.
