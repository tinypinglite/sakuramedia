---
outline: [2, 3]
description: "Three-layer curation in SakuraMedia: manual & smart playlists, timestamped Moments with orphan protection across file deletions, and standalone MP4 Clips."
---

# Collections: Lists, Moments & Clips

Not every movie needs the same level of commitment—some are keepers from start to finish, others shine for a single unforgettable frame, and a few have three-minute sequences you'll want to replay forever. SakuraMedia gives you three purpose-built curation layers:

| What You're Saving | Tool | Extra Disk Space? | Survives Deleting the Source Movie? |
| --- | --- | --- | --- |
| **Whole movies or dynamic rules** | **Standard Lists / Smart Lists** | None (database metadata only) | **Yes** (catalog number & list membership stay intact) |
| **A favorite frame & timestamp** | **Moments / Moment Collections** | Tiny (one `.webp` frame capture) | **Yes** (preserved as an **orphan moment**; auto-reattached if re-downloaded) |
| **A repeatable video sequence** | **Clips / Clip Collections** | Modest (standalone `.mp4` file) | **Yes** (independent video file, playable & bingeable anytime) |

---

## Standard Lists & Smart Lists

Open **Mine → Lists** in the sidebar (on mobile, tap **Mine** and switch to **Lists** at the top), then create either type:

### 1. Standard Lists

Curate movies like a music playlist with custom names and manual ordering. Adding a movie to a list never duplicates video files and never triggers a subscription. Built-in **Favorites** and **Recently Played** work as special system lists.

### 2. Smart Lists: Save Filters for Dynamic Collections {#smart-lists}

Lists carrying the **Smart** badge require zero manual upkeep—save a filter snapshot once, and any newly imported or updated movie that matches is **automatically included in real time**:

- **Combinable criteria**: Library status (Subscribed / Unsubscribed / Playable), **Watch status** (`Unwatched` / `Watching` / `Watched`), release year, resolution (`4K`, `1080P`, etc.), movie tags (AND / OR), [Media file tags](./import#media-file-tags) (e.g., `Chinese Sub`), specific actors, actor age range at release, heat range, exclude collection movies, and Regular vs. FC2.
- **Automatic & manual watch status**: Playing past `10 seconds` marks a movie **Watching**; reaching `80%` with less than `10 minutes` left marks it **Watched**. You can also toggle **Mark as watched / Mark as unwatched** anytime from a movie card context menu or detail page.

---

## Moments & Automatic Orphan Moment Claim

Whenever a standout frame flashes by:

- Press **`B`** in the desktop player (or tap **Add moment** on the control bar);
- Or right-click / long-press any frame in the thumbnail timeline and choose **Add moment**.

Saved frames live under **Mine → Moments**, where you can organize them into **Moment collections** or filter for uncollected items. Whenever playable media exists, clicking a moment jumps straight back to that exact second in the movie.

### Moments Migrate & Survive Upgrades or Deletions

This is one of SakuraMedia's biggest quality-of-life safeguards:

1. **Seamless upgrades across versions**: Download a sharper `4K` copy and delete the old `1080p` file—SakuraMedia automatically migrates your watch progress and every moment (including collection membership) to the best remaining media version.
2. **Orphan moments survive full deletion**: Delete every media file for a movie to free disk space, and your moments **do not disappear**—they become **orphan moments**, preserving their `.webp` screenshots, movie numbers, timestamps, and collections in both **Moments** and the movie detail page (only the play button is hidden).
3. **Automatic reattachment on re-download**: Whenever you re-download or re-import valid media for that movie number later, once thumbnails finish generating, the nightly `04:30` **Orphan moment claim** job (also runnable manually in Task Center) automatically reattaches those orphan moments to the new file so one-click seeking works again.

---

## Standalone Clips & Continuous Collection Playback

For favorite sequences you want to keep forever—even after deleting the full movie—cut them into standalone MP4 files:

1. Click the **scissors icon** at the top of the player's thumbnail timeline panel.
2. Pick a start frame and an end frame; the top bar displays the selected range and duration (default cap: `900 seconds / 15 minutes`, configurable via `media_clip_max_duration_seconds` in `config.toml`).
3. Click **Create**, give it a title, and find it under **Mine → Clips**.

<Screenshot variant="narrow" src="/images/readme-en/clip-selection.png" alt="Selecting a clip range on the thumbnail timeline" caption="Pick a start and end keyframe to cut a compact standalone MP4." />

<Screenshot src="/images/readme-en/clips-page.png" alt="Clips page and Clip Collections" caption="Gather highlight sequences from different movies into one clip collection and play them back-to-back." />

---

## Back Up What Matters Most

Dozens of terabytes of source movies rarely need full duplication, but your curated personal data is tiny and irreplaceable. **Regularly back up your mounted `./sakuramedia-data` runtime data directory**—it holds your PostgreSQL database, moment and cover caches, and all standalone clips under `/data/media-clips`. As long as that folder is safe, your entire personal media memory stays safe too.
