---
outline: [2, 3]
description: "Visual map of SakuraMedia desktop and mobile navigation, helping you jump straight to libraries, discovery, subscriptions, player, visual search, and settings."
---

# Interface & Workflow Guide

Once your backend is running and you've signed in, use this map to navigate both desktop and mobile clients and jump straight to the workflow you need. Haven't deployed the server yet? Start with [10-Minute Setup & First Play](/guide/quick-start).

[▶ Want a quick visual walkthrough first? Watch the 45-second product tour](/#demo)

## Interface at a Glance

<ScreenshotGrid :columns="2">
  <Screenshot loading="eager" src="/images/readme-en/desktop-mine.png" alt="Mine hub: Continue Watching, Recently Added, and Recently Subscribed" caption="Mine hub: pick up where you left off alongside recent imports and subscriptions." />
  <Screenshot loading="eager" src="/images/readme-en/desktop-discover.png" alt="Discover hub: Featured, Roam, and Rankings" caption="Discover hub: Featured picks, endless Roam, and multi-source Rankings." />
  <Screenshot loading="eager" src="/images/readme-en/desktop-image-search.png" alt="Visual and text frame search" caption="Search across thumbnails, plot images, and covers by frame or text." />
  <Screenshot loading="eager" src="/images/readme-en/clips-page.png" alt="Standalone Clips and Clip Collections" caption="Select start and end frames to save standalone MP4 clips and play collections back-to-back." />
</ScreenshotGrid>

---

## Desktop & Mobile Navigation Map

Desktop uses a **three-section persistent sidebar** built for setup, bulk maintenance, and timeline editing. Mobile uses **five bottom tabs plus a left management drawer**, keeping the full browsing, subscribing, and admin workflow within reach:

| Section | Desktop Sidebar | Mobile Equivalent | What It's For |
| --- | --- | --- | --- |
| **Mine** | `Mine`, `Lists`, `Moments`, `Clips` | Bottom tab **Mine** (top switcher: Mine / Lists / Moments / Clips) | Continue watching, recently added & subscribed items, favorites, ratings, and personal highlights |
| **Browse** | `Discover` (`Featured \| Roam \| Rankings`), `Movies`, `Actors`, `Tags`, `Libraries`, `PornBox` | Bottom tabs **Discover**, **Movies**, **Actors**, **PornBox** (Tags & Libraries in drawer) | Find new releases, roam your existing library, browse scan libraries & folders, view rankings, and filter by rich criteria |
| **Manage** | `System Overview`, `Media Management` (includes Media Import), `Download Tasks` (Download Tasks \| Resource Library), `Subscription Management`, `Task Center`, `System Settings` (includes Storage Connections) | Tap `☰` in the top-left of **Mine** to open the slide-out drawer | Add storage connections & libraries, import files, run health checks & dedup, track/redownload resources, and configure plugins |

::: tip Global top-bar shortcuts & interface language
Next to the desktop search bar you'll find quick buttons for **Text-to-Frame Search (`Tt`)**, **Search by image**, and the **notification bell**. The account card at the bottom left switches light/dark appearance and checks for client/server updates. Switch between English and Chinese anytime on the sign-in screen or under **System Settings → Appearance**.
:::

---

## Jump Straight to Your Goal

| What you want to do | Go to |
| --- | --- |
| Set up Storage Connections, mount read-only Scan Libraries (with NFO), and resolve unmatched files | [Storage Connections & Scan Libraries](./media-libraries) |
| Import existing movies into Managed Libraries, auto-tag 4K/subtitled files, and clean duplicates | [Import & Media Management](./import) |
| Search catalog numbers, manually scrape & diff single sources, browse Discover · Roam, manage actors, and configure auto-download or resource redownloads | [Discovery, Subscriptions & Auto-Download](./subscriptions) |
| Scrub with the thumbnail timeline, master shortcuts (`B` for moment / `S` for frame search), merge segments, cast, or use external players | [Playback, Shortcuts & Casting](./playback) |
| Search similar scenes or covers across your library using a screenshot or plain text | [Visual & Text Frame Search](./image-search) |
| Build auto-updating Smart Lists, manage orphan moments, and cut standalone highlight clips | [Collections: Lists, Moments & Clips](./collections) |
| Organize non-catalog personal videos and play entire collections on one stitched timeline | [PornBox Regular Videos](/guide/videos) |
| Migrate managed movies to 115 / Guangya or across cloud libraries via instant transfer without losing progress or moments | [Cross-Storage Media Transfer](/guide/media-storage-transfer) |
| Connect Emby, Jellyfin, fnOS, or Infuse via STRM, or let an AI Agent help find and acquire titles | [STRM Export & Agent Connect](/guide/strm-export) |
