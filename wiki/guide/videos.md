---
outline: [2, 3]
description: "Organize non-catalog personal videos, recordings, and short clips in PornBox with folder collections, custom sorting, and continuous cross-episode thumbnail timeline playback."
---

# PornBox Regular Videos

Alongside catalog-numbered JAV releases, you probably have personal videos, recordings, edits, or short clips with no catalog ID. **PornBox** gives those regular videos a clean space of their own—skipping catalog detection, actor linking, and subscription lookups so you get effortless folder imports, custom collection ordering, and continuous cross-video playback.

> For catalog-numbered titles where you want cover and actor scraping, use [JAV Movie Import](/manual/import).

---

## Two Ways to Add Regular Videos: Scan Library vs. Manual Import

### Option A: Create a Video Scan Library (Best for Existing Folder Trees)

If your personal videos are already organized into folders on local disks or 115 / Guangya Cloud, create a **Scan library → Videos** under **System Settings → Media libraries** (see [Storage Connections & Scan Libraries](/manual/media-libraries)):

- **Zero online scraping, intact hierarchy**: Preserves your nested folders as-is with **Folder collections** (toggle **All** vs. **Current folder**, set custom folder display names and covers) and **All videos** (`flat`) views.
- **One-click Play all per folder**: Click **Play all** inside any folder to queue the folder's videos in sequence with a stitched multi-video thumbnail timeline.

### Option B: Import into a Managed Library via Media Import (PornBox)

1. On desktop, open **Manage → Media Management → Media Import** (on mobile, open the left drawer and tap **Resource import**), then switch to **Videos** at the top.
2. Click **New Import**, choose any target **Managed library** (local drive or 115 / Guangya Cloud), and select the video files or folders you want to import.
3. **Optional collection assignment**: Assign the batch directly to an existing video collection—or create a new collection right inside the import dialog.
4. Review the import method (**Keep source files** is recommended; selecting **Delete source files after a successful import** removes the originals after import completes, so double-check before submitting) and click **Start import**.

Once the job finishes, open **Browse → PornBox** in the sidebar to see your videos (titles default to their source filenames).

> **Automatic thumbnail cover fallback**: Whenever thumbnails finish generating for a regular video without a cover (from either scan or import), SakuraMedia automatically copies the first local thumbnail as a standalone cover without making any outbound network requests.

---

## Video Collections & Custom Ordering

Open any video collection in PornBox to organize related series, creators, or themes together:

<Screenshot src="/images/readme-en/pornbox-collection.png" alt="PornBox video collection details" caption="Reorder episodes freely inside a collection and click Play all in the top right to watch in sequence." />

- One video can belong to multiple collections at the same time—collections store references and ordering only, never duplicating underlying video files.
- Deleting a collection removes only the grouping, leaving every video intact.

---

## Stitched Cross-Video Timeline Playback

Clicking **Play all** in the top-right corner of a collection unlocks one of PornBox's smoothest features:

<Screenshot variant="narrow" src="/images/readme-en/pornbox-timeline.png" alt="PornBox collection stitched thumbnail timeline" caption="The side panel stitches keyframes from every episode in the collection into one continuous strip—jump across videos with one click and bookmark moments anytime." />

- **One timeline across the whole collection**: The thumbnail panel stitches keyframes from Episode 1, Episode 2, Episode 3, and beyond into a single continuous scroll. Finishing one video automatically advances to the next, and clicking any frame jumps straight across episodes.
- **Moments & visual search work seamlessly**: Right-click any thumbnail on the stitched timeline and choose **Add moment**—the moment still binds accurately to that exact episode. When visual search is enabled, right-click **Similar image** works here too.
