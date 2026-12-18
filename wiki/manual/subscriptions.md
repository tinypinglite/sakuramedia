---
outline: [2, 3]
description: "Track actors quietly, configure visual torrent selection policies with live dry-run preview, and automate downloading and library imports."
---

# Discovery, Subscriptions & Auto-Download

SakuraMedia splits browsing from acquisition into two effortless steps: **browse and subscribe to the movies that catch your eye, and let the backend handle searching indexers, submitting downloads, and importing completed files automatically.**

---

## Search: Instant Local Lookup & Live Online Scraping

Use the top search bar to query by **movie number, title keywords, actor name, or tag**:

- **Local search by default**: Matches saved movies and actors simultaneously and displays whichever categories have hits.
- **Online search toggle**: On a fresh library—or whenever a title isn't in your database yet—toggle the **globe icon** on the right side of the search bar (or click **Fetch from external sources** in the empty state). Searching a movie number routes and queries your enabled plugins concurrently—merging fields per the global order and field priorities configured under **System Settings → Metadata sources**—and saves the result; searching an actor name looks them up via the built-in GFriends index.

<Screenshot src="/images/guide-en/online-search-network-toggle.png" alt="Online search toggle on the search bar" caption="Toggle the globe icon on the right to query enabled metadata plugins live for movie numbers and actors." />

### Single-Source Manual Scrape & Field Comparison {#manual-scrape}

Whenever a movie's cover, plot images, synopsis, cast, or tags look incomplete—or you want to pull specific fields from a particular metadata source—open the **More (`⋯`)** menu on its detail page and select **Manual scrape**:

- **Preview one source at a time**: Lists all enabled metadata plugins (sources matching the movie number's default routing rules are marked **Matched** and listed first) and lets you override the query number for that lookup. Clicking **Scrape** fetches only the selected source into a temporary preview without touching your saved movie yet.
- **Field-by-field diff and cherry-picking**: Compares **Current** vs. **Scraped** across all 11 fields (title, summary, cover image, plot images, release date, duration, maker, director, series, actors, tags) with **Missing / Changed / Same** status badges. Use **Select all**, **Missing only**, or **Clear**, then click **Apply selected fields**.
- **Chain multiple sources smoothly**: After applying, the sheet stays open so you can immediately switch to another source to fill remaining gaps (for example, adopting cast and artwork from R18.dev / JavBus first, then switching to DMM or JAV321 just for the summary).

---

## Discover Hub: Featured, Roam & Rankings

Open **Discover** from the sidebar (or mobile bottom tab) to explore three dedicated views:

### 1. Featured

Built from your favorites, lists, watch history, and moment collections (once you have at least 2 movies in your history, the bottom **Taste Profile** section reveals your frequently watched tags and suggested actors to follow):

- **Today's Picks**: Recomputed nightly, balancing taste affinity with per-actor and per-series diversity caps while demoting titles already surfaced in the past 30 days. Works cleanly even without Qdrant deployed.
- **Subscribed Actor Movies** / **Trending New Releases** / **Recommended Moments**: Catch up on recent releases from actors you follow alongside standout moments across your library.

### 2. Roam — Rediscover Your Existing Library

Not sure what to watch tonight? Switch to **Roam**. SakuraMedia mixes cards live across eight angles—unexplored tags, series deep dives, studio/director picks, vintage gems, unwatched backlog, hidden-gem actors, mystery picks, and (when visual search is enabled) cross-visual matches—deduplicated with at most two movies per actor per screen:

- **All movies**: Mixes playable titles with promising metadata-only movies so you can subscribe straight from the bottom-right button on any card.
- **Playable only**: Flip the toggle to browse strictly movies stored locally or on your cloud drive that are **ready to play right now**.

<Screenshot src="/images/readme-en/desktop-roam.png" alt="Discover · Roam masonry feed" caption="Discover · Roam lets you toggle between All movies and Playable only to rediscover your library." />

### 3. Rankings

Aggregates daily/weekly/monthly charts, top-rated lists, and TOP250 boards from your enabled ranking plugins (built-in **JavDB Rankings** and **More Movie Rankings**) so you can stay on top of what's trending.

---

## Actor Tracking, Cleanup & Movie Subscriptions

- **Subscribe to an Actor**: Open an actor's page and click Subscribe. Every night at `02:00`, **Subscribed actor movie sync** incrementally pulls her new release metadata into **Subscribed Actor Movies**. **Subscribing to an actor never auto-downloads her entire catalog**—subscribe individually to the specific titles you want to watch.
- **Create, Merge & Enrich Actors**: On the **Actors** page you can create local actors manually or import directly from **GFriends**; multi-select actors to batch-delete unlinked entries or open **Merge actors** (complete with **Suggested duplicates** based on GFriends aliases, similar names, and birthdays, plus choosing which primary record to keep). In the profile editor, manage primary name, aliases, optional display override, and **Crop avatar from cover** straight from solo/featured movie artwork.
- **Subscribe to a Movie**: Tells SakuraMedia *"I want this movie downloaded and imported."* Go ahead and subscribe to unreleased or hard-to-find titles; the backend will keep watching for them automatically.

---

## Configure Automatic Selection Policy {#selection-policy}

Before auto-download starts grabbing torrents, open **Manage → System Settings → Selection policy** (same entry in the mobile drawer) to define exactly what releases belong in your library:

| Dimension | Options & Default Behavior |
| --- | --- |
| **Sources & Thresholds** | Restrict by PT / BT kind or indexer allowlist; file size range (default `1 GiB – 40 GiB`), minimum seeders (default `≥ 1`), and maximum age in days |
| **Keyword Filters** | **Required keyword groups** (AND across groups, OR within a group; up to 20 groups) and **Excluded terms** (instant rejection—great for filtering out compilations or unwanted encoders) |
| **Preference Tiers & Sorting** | Define ordered **preferred keyword groups** (e.g., tier 1: `4K + Chinese sub`, tier 2: `Chinese sub`), combined with tie-breakers like size descending, seeders, publish date, or indexer priority |
| **Live Dry-Run Preview** | Enter any movie number at the bottom of the page and click Preview **without saving first**—SakuraMedia queries your live indexers with your draft rules and shows every candidate found, why each was rejected, and which release would win |

During automatic downloads, the backend tries submitting up to the top 5 qualifying candidates in rank order and fails over across bound download clients if one errors. Releases rejected by your selection policy **do not consume** retry attempts for older movies. If a cloud download client hits its daily or monthly offline quota (`quota_exceeded`), that client enters **Quota cooldown** and auto-download gracefully skips or pauses until reset.

> Note: Download clients can only bind to **Managed libraries** (not external scan libraries).

Want to hand-pick a specific torrent? Open **Magnet search** on any movie detail page to inspect live sizes, seeders, and indexers and submit a download manually.

---

## Track Every Step in Subscription Management

Open **Manage → Subscription Management** and check the status pills at the top to see exactly where each pending movie stands:

| Status | Meaning & Next Step |
| --- | --- |
| **Waiting for lookup** | Newly subscribed and queued for the next nightly lookup (`02:30` by default); trigger **Auto-download subscribed missing movies** in Task Center to run immediately |
| **No source yet** | Searched, but no candidate matched your selection policy yet. Releases under 90 days old keep checking indefinitely; older titles move to **Abandoned** after 3 fruitless rounds (click **Reset lookup** anytime to try again) |
| **Lookup failed** | Indexer request timed out or errored (does not consume retries); run Component diagnostics in **System Overview** to check indexer connectivity |
| **Downloading** | Sent to your download client; status syncs and auto-imports run every minute |
| **Import failed** | Download finished, but import failed or all files were skipped as under `256 MiB`. Inspect the import task in **Task Center** to fix the root cause (resetting lookup won't help here) |
| **Imported** | Ready to play—open the movie detail page and hit Play |

---

## Reuse & Batch-Redownload Past Sources in Resource Library

Switch to the **Resource Library** tab inside **Manage → Download Tasks** to browse every download source ever submitted (whether by auto-download, manual request, or plugins):

- **Rich filtering & protocol breakdown**: Filter by protocol (`eD2k`, `Magnet`, `Torrent → Magnet`, `HTTP`), media status (`Missing`, `In library`, `Downloading`), source indexer, deleted clients, and blacklisted or failed-only history.
- **Single / batch redownload & link export**: Re-acquire missing titles or migrate sources to a new client with **Batch redownload** (configurable submit delay to prevent rate limits, plus automatic skipping of titles that already have valid media), or copy/export resource links as text.
