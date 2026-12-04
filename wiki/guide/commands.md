---
outline: [2, 3]
---

# CLI Commands

All maintenance commands below run inside the backend container as the `app` user (assuming your container is named `sakuramedia`). Almost every day-to-day operation is available right in **Task Center** and **System Settings**—use the CLI mainly for account recovery or scripted maintenance.

---

## Account Recovery

### Reset Username & Password {#reset-account}

Locked out of your account? Recreate the single-user credentials and revoke all active sessions across devices:

```bash
# Interactive prompt for a new username and password
docker exec -it --user app -w /app sakuramedia python /app/cli.py reset-account

# Or pass them directly via flags
docker exec --user app -w /app sakuramedia python /app/cli.py reset-account \
  --username admin --password 'your-strong-password'
```

---

## Trigger Background Jobs (`aps`)

The `aps` command group automatically exposes all 21 built-in jobs plus any jobs registered by enabled plugins. Triggered runs show up live in **Task Center**:

```bash
# List all available job subcommands
docker exec --user app -w /app sakuramedia python /app/cli.py aps --help

# Common manual triggers
docker exec --user app -w /app sakuramedia python /app/cli.py aps sync-subscribed-actor-movies
docker exec --user app -w /app sakuramedia python /app/cli.py aps auto-download-subscribed-movies
docker exec --user app -w /app sakuramedia python /app/cli.py aps scan-media-files
docker exec --user app -w /app sakuramedia python /app/cli.py aps claim-media-points
docker exec --user app -w /app sakuramedia python /app/cli.py aps generate-media-thumbnails
docker exec --user app -w /app sakuramedia python /app/cli.py aps index-image-search
docker exec --user app -w /app sakuramedia python /app/cli.py aps sync-strm-export
```

---

## Plugin Management (`plugins`) {#plugin-management}

```bash
# List installed plugins and enabled state
docker exec --user app -w /app sakuramedia python /app/cli.py plugins list

# Install from a container-local .zip archive or directory (enabled automatically unless --no-enable is passed)
docker exec --user app -w /app sakuramedia python /app/cli.py plugins install /data/plugin.zip

# Enable / disable / remove a plugin
docker exec --user app -w /app sakuramedia python /app/cli.py plugins enable <plugin_id>
docker exec --user app -w /app sakuramedia python /app/cli.py plugins disable <plugin_id>
docker exec --user app -w /app sakuramedia python /app/cli.py plugins remove <plugin_id>

# Developer validation: check directory layout, manifest, and i18n catalogs
docker exec --user app -w /app sakuramedia python /app/cli.py plugins check /path/to/plugin_dir

# Clear field-ownership locks held by a plugin on movie or actor fields (useful after removing a metadata plugin)
docker exec --user app -w /app sakuramedia python /app/cli.py plugins clear-field-owners \
  --entity movie --plugin-id <plugin_id>
```

After installing, enabling, disabling, or removing plugins via CLI, run `docker restart sakuramedia` so the running server reloads the active plugin registry.

---

## Database & Low-Level Maintenance

The container entrypoint automatically waits for PostgreSQL and runs schema migrations on startup—invoke these manually only when troubleshooting:

```bash
# Wait for PostgreSQL readiness and bootstrap persistent runtime secrets
docker exec --user app -w /app sakuramedia python /app/cli.py wait-db --timeout 60 --interval 2

# Initialize a fresh database or apply incremental schema migrations
docker exec --user app -w /app sakuramedia python /app/cli.py initdb
docker exec --user app -w /app sakuramedia python /app/cli.py migrate

# Crop missing vertical thin covers for legacy movies
docker exec --user app -w /app sakuramedia python /app/cli.py backfill-movie-thin-cover-images
```
