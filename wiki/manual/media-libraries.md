---
outline: [2, 3]
description: "Configure Storage Connections and choose between Managed libraries (auto-download & organize) and Read-Only Scan libraries (NFO sidecars, unmatched queue, empty-root guard)."
---

# Storage Connections & Scan Libraries

SakuraMedia separates underlying storage credentials into standalone **Storage Connections** and supports two media library modes on top of them: **Managed libraries** and **Scan libraries**. Whether you are building an automated acquisition library from scratch or mounting an existing NAS/cloud archive read-only, you can pick the exact workflow you need.

---

## Step 1: Add a Storage Connection

Open **Manage → System Settings → Storage Connections** on desktop (or **Storage Connections** in the mobile drawer) to connect local disks, 115 Cloud Drive, or Guangya Cloud Drive:

- **Share credentials without session conflicts**: Cloud drive cookies and account sessions live at the Storage Connection level. Multiple libraries—such as a **JAV scan library**, a **Videos scan library**, and a **Managed download library**—can share one connection without kicking each other offline.
- **Connection testing & capacity**: Cloud connections support one-click **Test connection** checks (validating auth, API reachability, and folder access) alongside reported storage space usage.
- **Safety guard**: A storage connection can only be deleted after all media libraries attached to it have been removed.

---

## Step 2: Managed Library vs. Scan Library

Go to **Manage → System Settings → Media libraries**, click Add, choose a Storage Connection, and pick a mode:

| Comparison | Managed Library (`managed`) | Scan Library (`external_scan`) |
| --- | --- | --- |
| **Purpose** | **Automated download & organized archive** | **In-place read-only external indexing** |
| **Content kind** | General managed storage (holds both JAV and Video imports) | Explicitly scoped to **JAV Movies** or **Videos** |
| **How media enters** | Auto-download, manual download, or one-shot **Media Import** | Mounts one or more existing **Scan folders** and scans on a schedule |
| **File ownership** | Managed: organizes imported/downloaded files into the library root | **Strictly read-only**: never moves or renames files; deleting records or the library **never deletes source files** |
| **Downloader / Import target** | **Supported** (downloaders and Media Import list managed libraries only) | Not supported (cannot be used as a download or manual-import target) |
| **Cross-storage transfer** | **Supported** (Local → 115 / Guangya, same-cloud transfers, and 115 ↔ Guangya instant transfer for locally migrated media) | Not supported (strictly read-only; cannot act as transfer source or target) |
| **File validity reconciliation** | Nightly `04:00` **Media file scan** job | Reconciled independently via each library's **Auto-scan external libraries** or manual scan |

::: tip Mix and match freely
A typical setup uses a **Managed library** for new subscriptions and automatic downloads, alongside one or more **Scan libraries** pointing read-only at existing NAS archives or cloud folders.
:::

---

## Configure an External Scan Library

After choosing a Storage Connection, **Scan library**, and content kind in the wizard, configure these options:

### 1. Scan Folders (Multi-Root)

Click **Add folder** to browse the Storage Connection's directory tree. A single scan library can watch multiple root folders (for example, `/mnt/jav-2024` and `/mnt/jav-2025` together).

### 2. Auto-Scan Interval & Cloud Rate Limits

- **Local disk connections**: Defaults to scanning every `30` minutes.
- **115 / Guangya Cloud connections**: Defaults to `1440` minutes (once per day). Setting a cloud scan interval below `60` minutes displays a rate-limit warning.
- Every `5` minutes, the built-in **Auto-scan external libraries** scheduler job checks for due libraries and queues incremental scans automatically.

### 3. Content Kind Behavior, NFO & Sidecar Support

- **Videos (`video`)**: **Never scrapes online metadata** and preserves your folder hierarchy. Defaults to **Folder collections** (`folder_collection`) or **Flat grid** (`flat`); once thumbnails generate, any video missing a cover automatically copies its first thumbnail as a standalone cover.
- **JAV Movies (`jav`)**: Extracts movie numbers from filenames or sidecar NFO files and links/creates movie metadata:
  - **Local connections (sidecars supported)**:
    - **Prefer sidecar NFO and local artwork**: Compatible with `movie.nfo` (in dedicated single-movie folders) and `<filename>.nfo` (including `CD1/CD2` multipart stripping) from Kodi, Emby, Jellyfin, MDCX, Javinizer, and SakuraMedia exports, plus local `poster` / `fanart` / `thumb` images.
    - **Fallback to online metadata scraping when NFO is missing**: Automatically routes and merges online metadata from enabled plugins according to your **Metadata sources** rules when NFO is absent or lacks a catalog number.
    - **Lock NFO metadata against automatic refresh**: Prevents scheduled refreshes from overwriting curated NFO data; you can also enable importing `extrafanart` plot images and matching sidecar subtitles.
  - **115 / Guangya Cloud connections (online scraping only)**: To avoid excessive small-file reads and cloud rate limits, cloud providers do not read sidecars—scans extract catalog numbers from filenames and scrape metadata online.
  - **Auto-subscribe on match**: Successfully indexed JAV movies are automatically marked as subscribed (and removed from the blocklist, matching managed imports) so auto-download won't fetch duplicate copies.

---

## Browse Libraries & Customize Folders

Open **Browse → Libraries** in the desktop sidebar (or **My Content → Libraries** in the mobile drawer) for the library-centric workspace:

- **Library overview wall**: Filter by **All / Scan / Managed**, inspect item counts, unmatched badges, and active scan status, and click **Scan all** or **Scan now** on any library.
- **Single-library detail view**:
  - **JAV scan libraries**: Switch between **Movies** (poster grid), **Folders** (directory hierarchy), and **Unmatched**.
  - **Video scan libraries**: Switch between **Folders** and **All videos** (`flat`). Inside folder view, toggle between **All (with subfolders)** and **Current folder**, and click **Play all** to binge the current folder continuously with a stitched multi-episode thumbnail timeline.
  - **Custom folder metadata**: Click **Edit folder info** on any folder to set a custom display name or promote a video's artwork as the folder cover.

---

## Resolve Unmatched Files (JAV Scan Libraries)

Files with messy names, missing catalog numbers, incomplete NFOs, or failed scrapes never pollute your movie catalog—instead they land in the library's **Unmatched** tab with four resolution paths:

1. **Match metadata**: Search a movie number or keyword across both your local movie catalog and enabled metadata plugins, then bind the file in one click.
2. **Create movie**: For obscure or custom titles not listed online, fill in movie number, title, actors, and tags manually (optionally using the preview frame as the cover). If the number already exists locally, you can link directly.
3. **Retry scrape**: Re-run scraping on one item or **Retry all** after fixing network/proxy settings.
4. **Ignore / Restore**: Move non-movie extras into **Ignored** to keep the unmatched badge clean; restore any item to pending anytime.

Local unmatched files also support **Play preview**. If you later rename the file cleanly or drop an NFO alongside it on disk, the next scan **automatically re-matches and promotes it**.

---

## Read-Only Safety & Empty-Root Protection

- **Deleting records or libraries never deletes source files**: Deleting individual external-scan media or deleting an entire scan library (purging index records) only removes rows in SakuraMedia's database—it **never deletes original videos or NFO files** on disk or cloud drives.
- **Automatic re-linking on rename/move**: When files are moved or renamed inside a scan root, external file IDs and content hashes help preserve media IDs, watch progress, and moments.
- **Empty-root unmount guard**: If a scan root previously held `≥ 20` valid media items and suddenly returns `0` videos (e.g., an unmounted NAS share or offline drive), SakuraMedia triggers a warning and **refuses to bulk-mark existing records invalid** until the root recovers.
