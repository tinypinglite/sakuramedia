---
outline: [2, 3]
description: "Import local or 115 / Guangya cloud movies into managed libraries, detect duplicate files, clean up invalid records, and manage media tags."
---

# Import & Media Management

Whether your movies live on local drives or 115 / Guangya Cloud, **Media Management** is your central workspace for importing files, finding duplicates, cleaning up invalid records, and transferring media across libraries.

> This page covers JAV movie import, Media file tags, and duplicate/invalid cleanup for **Managed libraries**. If you want to mount existing folders read-only (with NFO & unmatched handling), see [Storage Connections & Scan Libraries](./media-libraries). For non-catalog personal videos and shorts, see [PornBox Regular Videos](/guide/videos).

---

## Import Existing JAV Movies (Managed Libraries Only)

1. **Open the import view**: On desktop, go to **Manage → Media Management → Media Import**. On mobile, open the left drawer and tap **Resource import**.
2. **Choose source files**: Switch to **JAV Movies → New Import**, pick a target **Managed library** (the dropdown lists managed libraries only, never scan libraries), and check the files or folders you want in the source browser (click **Select current directory** to import an entire folder).
3. **Pick an import method and submit**:
   - **Keep source files** *(recommended)*: Automatically creates **hardlinks** on the same mount point—instant and using zero extra disk space—or falls back to copy across filesystems.
   - **Delete source files after a successful import**: Copies into the managed library, verifies the import, and deletes the originals to reclaim staging space (irreversible—never select this for active seeding files).
   - **Import in place (no file copy)**: References the source path directly without copying or hardlinking. Moving or renaming the file externally later will mark the media invalid.

Imports run as one-shot tasks (they do not watch source folders continuously). Track succeeded, skipped, and failed items in **Task Center**:

| Common Skip / Failure Cause | How to Fix |
| --- | --- |
| **Catalog number not detected** | Messy filename; click **Match manually** on the failed item and enter the correct movie number |
| **Metadata or cover fetch failed** | Run Component diagnostics in **Manage → System Overview** and check [Metadata Plugins, Network & Proxy FAQ](/faq#metadata-network-proxy) |
| **Skipped as too small** | Files under `256 MiB` are skipped by default to filter out trailers and samples; lower `allowed_min_video_file_size` in Advanced settings or `config.toml` if needed |

::: info Importing automatically activates movie subscription
Successfully imported JAV movies are marked as **Imported** (subscribed with media), so they will not trigger duplicate auto-downloads.
:::

---

## Auto-Tag 4K, Subtitles & Uncensored Releases with Media File Tags {#media-file-tags}

A single movie number often has multiple releases (`4K`, Chinese subtitles, uncensored leaks, etc.). Automatic rules inspect filenames and torrent release titles during import and tag each media file so you can filter by quality in Movies or [Smart Lists](./collections#smart-lists):

1. Open **System Settings → Media file tags** (same entry in the mobile drawer) and click **Add media file tag**.
2. Enter a tag name (e.g., `Chinese Sub`, `4K`), add **Include terms** (one per line; any match triggers the tag, such as `-C`, `ch`, `4K`), and optionally add **Exclude terms** (exclusions take priority over include terms).
3. Use the **Rule tester** card below to test real filenames and release titles immediately.
4. After changing rules, click the retag button at the bottom of the page (or run **Media file tag retag** in Task Center) to retroactively update existing JAV media. Media whose tags were edited manually on the movie detail page are flagged as manually managed and **will never be overwritten** by automatic retagging (you can click **Restore automatic tags** anytime).

---

## Deduplication, Multi-Version Cleanup & Invalid Media

Use the four maintenance tabs across the top of **Manage → Media Management**:

- **Media list**: Filter all media across libraries by library, resolution, codec, or validity, and select items from the same managed source library to start a **[Cross-Storage Media Transfer](/guide/media-storage-transfer)** (supporting Local → 115 / Guangya, same-cloud transfers, and 115 ↔ Guangya instant transfers for locally migrated media).
- **Duplicate media**: Uses sampled file fingerprints to catch **byte-identical redundant copies** even across folders and libraries. The cleanup view always enforces keeping at least one copy per group so you never accidentally delete the last file.
- **Multi-version movies**: Groups catalog numbers that have 2 or more media files (for example, both `1080p` and `4K`; VR releases are excluded by default—check **Include VR** to show them) so you can compare quality and file size and keep the best version.
- **Invalid media**: The nightly `04:00` **Media file scan** job reconciles whether underlying files in **managed libraries** still exist (115 uses rate-limited full-library manifest reconciliation to avoid per-file anti-abuse triggers; external scan libraries reconcile independently via their own scheduled/manual scans). Before deleting invalid entries, **verify it isn't a disconnected NAS drive or temporary cloud outage**; delete the records only once you confirm the files are truly gone.

---

## What Each Delete Action Affects (Important)

Before cleaning up files, understand how each action affects storage, subscriptions, and saved moments:

| Action | Underlying Video File | Movie Subscription | Saved Moments & Progress |
| --- | --- | --- | --- |
| **Delete one managed media version** | Removes that file link from the managed library | **Stays subscribed** (if no media remains, auto-download may search for it again) | If another valid media version exists for the same movie, progress and moments **migrate automatically**; if none remains, moments are preserved as **orphan moments** |
| **Delete external-scan media or scan library** | **Never deletes** any original file on disk or cloud drives (removes index rows only) | Follows the same rule if subscribed with no remaining media | Same as above; standalone clips and orphan moments remain intact |
| **Delete media & force unsubscribe** | Deletes all associated media files | **Unsubscribed** (stops automatic lookup) | Standalone clips remain intact; moments remain attached to the movie as orphan moments |
| **Block movie** | Requires the movie to be unsubscribed first | Added to **Blocked movies** and hidden from recommendations and Roam; searching or re-subscribing automatically unblocks it | — |
| **Delete record in Download Tasks** | Dialog lets you choose whether to also delete the remote torrent task and downloaded files | Unchanged | Never removes already-imported library records; however, if your library shares hardlinks or in-place paths with your download folder, be mindful of seeding |
