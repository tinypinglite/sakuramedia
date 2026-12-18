---
outline: [2, 3]
description: "Deploy offline local vision models (MobileCLIP, SigLIP2, or JoyTag) with Qdrant to search library thumbnails, stills, and covers by frame or natural-language text."
---

# Visual & Text Frame Search

Some favorites—a specific lighting mood, composition, outfit, or setting—can never be captured by standard metadata tags. With visual and text search, you can start from the frame in front of you (or a short natural-language description) and surface matching scenes across your entire library.

> **Prerequisite**: Deploy `Qdrant` and a vision embedding container matching your hardware (`MobileCLIP`, `SigLIP2`, or `JoyTag`) as described in [10-Minute Setup: Enable Similar Movies & Visual Search](/guide/quick-start#optional-image-search), then enable both toggles under **System Settings → Advanced settings**. Search runs strictly against images indexed from your own library—100% local and private, with nothing sent to external servers.

::: tip Note on Text-to-Frame Search (`Tt`)
All three models support **image-to-frame search**. **Only `SigLIP2`** (with `TEXT_TOWER_ENABLED="true"`) supports natural-language **text-to-frame search (`Tt`)**. `MobileCLIP` and `JoyTag` are image-only services and return HTTP `503` for text queries.
:::

---

## Three Ways to Start a Search

1. **Search the current frame while watching**: Press **`S`** in the desktop player (or tap **Search frame** on the control bar). SakuraMedia pauses playback, captures the active video frame (falling back to the nearest timeline thumbnail if hardware capture is restricted), and opens visual search results.
2. **Right-click / long-press any thumbnail or plot image**: In the player thumbnail panel or on a movie detail page's plot images, choose **Similar image** from the context menu.
3. **Upload any image or describe a scene from the top bar**: Click the **image icon** inside the desktop search bar to upload any local picture (supports JPG, PNG, WEBP, and Apple **HEIC**), or click **`Tt`** to type a scene description in English or Chinese (e.g., *"sunset by the beach"* or *"floor-to-ceiling window at night"*).

<Screenshot src="/images/readme-en/thumbnail-menu.png" alt="Launch visual search from a thumbnail context menu" caption="Right-click any thumbnail and choose Similar image, or press S during playback to search the current frame." />

---

## Three Search Targets & Precision Filters

At the top of the Image Search page, switch freely between **Image / Text** input and which indexed image set to search:

| Search Target | What It Searches | What Clicking a Result Does |
| --- | --- | --- |
| **Thumbnail** | Chronological keyframes extracted from imported playable videos | Jumps straight into that movie at the **exact second** |
| **Plot Image** | Official scraped plot stills (searchable even before you download the video) | Opens the movie detail page so you can inspect or subscribe |
| **Cover** | Posters and cover artwork across your catalog | Finds movies with visually similar covers and aesthetics |

<Screenshot src="/images/readme-en/desktop-image-search.png" alt="Visual frame search results page" caption="Results rank from highest visual similarity down; expand the top-right filter panel to narrow by movie scope or subscribed actors." />

### Handy Filtering Tricks

Open the filter panel next to the search bar to sharpen your results:

- **Exclude current movie**: When searching from a movie you're watching, check **Exclude current movie** to skip adjacent frames from the same file and uncover matching scenes across **other movies**.
- **Current movie only**: Flip it around to find every recurring moment of a specific scene inside a two-hour video.
- **Filter by subscribed actors**: Restrict results to **only selected actors** or **exclude selected actors**.

---

## Why Don't Newly Imported Movies Appear in Visual Search Yet?

Indexing runs as a two-stage background pipeline: **first, `Media thumbnail generation` (every 30 minutes by default) extracts keyframes; then `Image search index build` (every 5 minutes by default) encodes them with your vision embedding service (`MobileCLIP` / `SigLIP2` / `JoyTag`) and upserts vectors into Qdrant.**

Want to search a fresh batch right away? Open **Manage → Task Center** and trigger those two jobs in order. If connection errors appear, check embedding and vector index health in **Manage → System Overview**.

## Switching Vision Models Later

`MobileCLIP`, `SigLIP2`, and `JoyTag` use separate embedding spaces that cannot be mixed. After swapping the embedding container and restarting the backend, SakuraMedia automatically pauses visual search and prompts for a rebuild—open **Manage → System Settings → System maintenance** (or **System Overview**) and click **Rebuild image search index**.
