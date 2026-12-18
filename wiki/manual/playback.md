---
outline: [2, 3]
description: "Keyframe thumbnail timeline playback, keyboard shortcuts (B for Moments, S for frame search), multi-part merging, subtitles, DLNA casting, and external players."
---

# Playback, Shortcuts & Casting

Once a movie has at least one valid file in the media list at the bottom of its detail page, you can start watching immediately. Decoding runs natively on the client with hardware acceleration—no forced server transcoding—preserving original quality while keeping NAS CPU usage near zero.

[▶ Watch the 45-second product tour](/#demo)

---

## Version Switching, Resume & Multi-Part Merged Playback

- **Per-Media Resume & Version Switching**: When a movie has multiple resolutions or library copies, click any version to play it. Watch progress is saved per media file and prompts to resume automatically when you return.
- **Seamless Multi-Part Playback**: For older movies split across `CD1 / CD2` files, open the **More (`⋯`)** menu on the movie detail page and choose merged playback (with checkboxes to pick segments). The player chains all segments into one continuous playlist and stitches their thumbnail timelines together.
- **Broken Interleave Recovery**: If a poorly muxed local or cloud file fails to start due to bad audio/video interleaving, the player can automatically switch to compatible demuxed playback or fall back to muted video playback.

---

## Thumbnail Timeline & Frame-Level Actions

Both desktop and mobile players include a chronological thumbnail panel on the right (toggle it anytime from the top-right button; switch grid density with `2 / 3 / 4 / 5`; toggle the lock icon to follow or unfollow playback):

<Screenshot src="/images/readme-en/desktop-player.png" alt="Player with right-side thumbnail timeline" caption="Keyframes from the entire movie unfold on the right—toggle the lock icon to follow playback, or tap the scissors icon to cut a clip." />

<Screenshot variant="narrow" src="/images/readme-en/thumbnail-timeline.gif" alt="Scrolling the thumbnail timeline" caption="Unlock auto-follow to scroll freely through the entire movie and click any frame to jump straight there." />

- **Right-click / Long-press Menu**: On any thumbnail, open the context menu to **Play**, **Add moment**, **Similar image** (visual search), or **Save to device**.
- **Bookmark & Search While Watching**: No need to hunt in the side panel—both the desktop bottom bar and the mobile floating bar put **Add moment** and **Search frame** right under your thumb.

---

## Desktop Shortcuts & Mobile Gestures

Press `?` (`Shift + /`) inside the desktop player anytime to view the shortcut overlay:

| Category | Key / Action | Function |
| --- | --- | --- |
| **Core Actions** | `B` | **Bookmark the current timestamp as a Moment** |
| | `S` | **Pause, capture the current frame, and launch visual search** (requires image search enabled) |
| **Playback & Fullscreen** | `Space` / Double-click | Play / Pause (double-click toggles in-app fullscreen) |
| | `F` / `Esc` | Toggle / Exit in-app fullscreen |
| **Precision Seeking** | `←` / `→` | Seek back 2s / forward 2s |
| | `J` / `L` | Seek back 10s / forward 10s |
| | `,` / `.` | **Step backward / forward one frame** (ideal for grabbing an exact frame) |
| | Number keys `0` – `9` | Jump straight to `0%` – `90%` of the video |
| **Volume & Speed** | `↑` / `↓` / Mouse wheel / `M` | Volume ±5% / Mute toggle |
| | `[` / `]` | Playback speed `-0.25x` / `+0.25x` (range `0.25x – 4.0x`) |

**Mobile Landscape Gestures**: Playback automatically enters fullscreen landscape. **Swipe up/down on the left half** to adjust in-app brightness, and **swipe up/down on the right half** to adjust system media volume; exiting playback restores your original screen brightness.

---

## External Subtitles, External Players (Including VR) & DLNA Casting

- **Subtitles**: Click the subtitle icon in the control bar to switch between attached external subtitles. Missing Chinese subtitles? Install the [SubtitleCat Chinese Subtitles plugin](/guide/plugins#subtitles-automation) to fetch them automatically or on demand.
- **External Players & VR Playback**: On **Windows, macOS, and Android**, configure your favorite external player (such as IINA, PotPlayer, MPV, or a mobile VR player) under **System Settings → External player**, or launch one ad hoc from a movie detail page with your choice of backend proxy or 302 direct stream. **For VR movies, simply launch them in your dedicated external VR player.**
- **LAN DLNA Casting**: Watch on a TV or projector by opening the cast menu to discover DLNA renderers on your local network, push a signed stream URL, and control playback progress right from the client remote panel.
