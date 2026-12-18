---
outline: [2, 3]
description: "Batch-migrate managed movies from local disks to 115 or Guangya Cloud (or between cloud libraries) via instant transfer while preserving watch progress, thumbnails, and moments."
---

# Cross-Storage Media Transfer

When your local NAS drive runs short on space and you want to move watched keepers to cloud storage—or when you want to rebalance media across 115 and Guangya Cloud libraries or accounts—you don't have to delete and re-import them. **Media storage transfer** batch-migrates existing library entries to a target media library—**swapping only the underlying storage location while keeping the same media record and every piece of personal data intact.**

---

## Supported Transfer Directions

The UI automatically lists eligible target managed libraries based on the transfer protocols implemented by your source and target providers. **Cross-storage transfer only operates between Managed libraries** and only for matched media items (strictly read-only [External Scan Libraries](/manual/media-libraries) cannot serve as transfer sources or targets):

| Direction (Managed → Managed) | Support | Notes & Prerequisites |
| --- | --- | --- |
| **Local → 115 / Guangya Cloud** | **Supported** | On local export, SakuraMedia computes and caches full `MD5`, `SHA-1`, and `GCID` hashes in a single pass; target cloud libraries use pure instant hash transfer |
| **115 → 115** (same account or cross-account) | **Supported** | Works even for files imported directly into 115; reads cached `SHA-1` or falls back to `storage_ref["sha1"]` and serves byte-range challenges via Range reads (for very old entries missing `sha1`, run **Media content hash backfill** first) |
| **Guangya → Guangya** (same account or cross-account) | **Supported** | Works even for files imported directly into Guangya; reads cached `MD5` and falls back to querying cloud file details on the fly when missing |
| **115 ↔ Guangya Cloud** (cross-cloud) | **Conditional** | Succeeds when the media record already caches the hash required by the target (`SHA-1` for 115, `MD5` for Guangya). **Files originally migrated from local storage** carry all three cached hashes permanently across cutovers, so they can move freely between 115 and Guangya. Files imported directly into one cloud only have that provider's native hash—target libraries still appear in the selector, and items lacking the required hash are safely skipped |
| **Any Managed → Local** | **Not supported** | Local storage implements the transfer source protocol only and cannot act as a transfer target |

Every transfer follows two core safety guarantees:

1. **Instant transfer only (zero full-file re-uploads)**: Both 115 and Guangya targets use cloud instant hash transfer exclusively and never fall back to slow regular uploads. If 115 requests a range verification challenge, SakuraMedia reads only the small requested byte range from the source (local disk or source cloud). Any file that misses instant transfer or lacks the target's required hash is skipped safely while the source record and file stay untouched.
2. **Double verification before cutover**: SakuraMedia verifies the source before cutover, then re-verifies the staged cloud copy's filename, byte length, hash/details, and directory visibility. **Media ownership switches and the source managed file is cleaned up only after the cloud target is 100% confirmed.**

---

## What Stays Intact After Transfer?

Because SakuraMedia updates the existing media record in place instead of deleting and recreating it, everything carries over untouched:

- Movie or PornBox video association, media ID, resolution/codec info, cached full content hashes (`MD5` / `SHA-1` / `GCID`), and media file tags;
- **Last watch position**, **full thumbnail set**, **saved moments & moment collections**, and **standalone clips**;
- Movie-level external subtitle records (embedded subtitles travel inside the video stream; external subtitles and standalone clips stay in the backend's `/data` directory) as well as visual search vectors.

---

## Transfer in Three Steps

1. Make sure both your source and target **Storage Connections** and their **Managed libraries** are configured and healthy under **System Settings** (test with 1–2 non-critical movies first).
2. Open **Manage → Media Management → Media list**, filter to **one managed source library**, select the media items to move, click **Transfer**, choose your target managed library (115 or Guangya Cloud), and confirm.
3. Monitor serial progress in **Manage → Task Center**, then click **View migration results** when finished to review the breakdown of `Transferred / Skipped / Failed / Source file unconfirmed`.

::: warning Safety boundaries & seeding reminder
- **Local hardlinks and seeding**: A successful transfer from a local managed library removes **only the file link inside your managed local library directory** and never touches qBittorrent tasks. If your local library hardlinked from your downloads folder, the seeding copy remains until you stop and remove it in qBittorrent (which is when disk space is actually reclaimed).
- **Local "Import in place" keeps source files**: Local in-place imports only apply to the manual import directory, and source cleanup after transfer **intentionally keeps in-place source files untouched**. Delete them manually if you want to reclaim space after verifying the transfer.
- **Cloud source cleanup & 115 Cookie requirement**: A successful transfer out of a 115 or Guangya managed library removes the original cloud file from the source library (leaving the newly staged copy in the target library untouched). Same-account transfers across different libraries follow the same instant-transfer, verify, and delete-source flow. 115 instant-transfer targets require an Android, WeChat Mini Program, or Alipay Mini Program device Cookie.
- **Exclusive lock protection**: Avoid editing source/target library settings or upgrading/removing their storage plugins while a transfer is active. If an unexpected power loss leaves an item marked **Source file unconfirmed**, SakuraMedia will never guess—follow the task detail report to verify it manually.
:::
