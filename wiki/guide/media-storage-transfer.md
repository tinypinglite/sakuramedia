---
outline: [2, 3]
---

# Cross-Storage Media Transfer

When your local NAS drive runs short on space and you want to move watched keepers to cloud storage, you don't have to delete and re-import them. **Media storage transfer** batch-migrates existing library entries to a target media library—**swapping only the underlying storage location while keeping the same media record and every piece of personal data intact.**

---

## Supported Transfer Directions

The UI automatically lists safe transfer targets supported by your source and target provider combination. The current official implementation supports **Local Storage Library → 115 Cloud Drive Library**:

1. **Zero-bandwidth instant transfer only**: The target uses 115 instant hash transfer exclusively (never falling back to slow regular uploads). If a file misses instant transfer on 115, it is skipped safely while your local file and record stay untouched.
2. **Double verification before cutover**: SakuraMedia verifies local file size and `SHA-1` before transfer, then re-verifies the cloud filename, byte length, hash, and directory visibility after 115 responds. **Media ownership switches and the local library link is removed only after the cloud copy is 100% confirmed.**

---

## What Stays Intact After Transfer?

Because SakuraMedia updates the existing media record in place instead of deleting and recreating it, everything carries over untouched:

- Movie or PornBox video association, media ID, resolution/codec info, and media file tags;
- **Last watch position**, **full thumbnail set**, **saved moments & moment collections**, and **standalone clips**;
- Movie-level external subtitle records (embedded subtitles travel inside the video stream; external subtitles and standalone clips stay in the backend's `/data` directory) as well as visual search vectors.

---

## Transfer in Three Steps

1. Make sure both your local library and 115 Cloud Drive library are configured and healthy under **System Settings → Media libraries** (test with 1–2 non-critical movies first).
2. Open **Manage → Media Management → Media list**, filter to **one local source library**, select the media items to move, click **Transfer**, choose your target 115 library, and confirm.
3. Monitor serial progress in **Manage → Task Center**, then click **View migration results** when finished to review the breakdown of `Transferred / Skipped / Failed / Source file unconfirmed`.

::: warning Safety boundaries & seeding reminder
- **Hardlinks and seeding**: A successful transfer removes **only the file link inside your managed local library directory** and never touches qBittorrent tasks. If your local library hardlinked from your downloads folder, the seeding copy remains until you stop and remove it in qBittorrent (which is when disk space is actually reclaimed). If you used **Import in place** pointing directly at your download directory, removing the source file will disrupt seeding—verify before transferring.
- **Exclusive lock protection**: Avoid editing source/target library settings or upgrading/removing their storage plugins while a transfer is active. If an unexpected power loss leaves an item marked **Source file unconfirmed**, SakuraMedia will never guess—follow the task detail report to verify it manually.
:::
