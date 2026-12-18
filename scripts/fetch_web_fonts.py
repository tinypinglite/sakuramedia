#!/usr/bin/env python3
"""Mirror Flutter Web CanvasKit fallback fonts (Roboto + CJK + Symbols/Emoji) locally.

Reads exact relative URLs from the active Flutter SDK's web engine sources so
offline/self-hosted builds stay aligned with the SDK without bundling giant
fonts into native app installers.
"""

from __future__ import annotations

import argparse
import os
import re
import shutil
import sys
import time
import urllib.error
import urllib.request
from concurrent.futures import ThreadPoolExecutor, as_completed
from pathlib import Path

FONT_CDN_BASE = "https://fonts.gstatic.com/s/"
DEFAULT_FAMILY_PREFIXES = (
    "Noto Sans SC",
    "Noto Sans JP",
    "Noto Sans TC",
    "Noto Sans HK",
    "Noto Sans Symbols",
    "Noto Sans Symbols 2",
    "Noto Color Emoji",
)
_MAX_WORKERS = 8
_MAX_ATTEMPTS = 3
_TIMEOUT_SECONDS = 30.0
_ROBOTO_PATTERN = re.compile(r"(roboto/[^\s'\"`]+\.woff2)")
_NOTO_FONT_PATTERN = re.compile(
    r"NotoFont\(\s*['\"]([^'\"]+)['\"]\s*,\s*['\"]([^'\"]+\.woff2)['\"]\s*,?\s*\)"
)


def _resolve_flutter_root(explicit: str | None) -> Path:
    candidates: list[Path] = []
    if explicit:
        candidates.append(Path(explicit).expanduser())
    env_root = os.environ.get("FLUTTER_ROOT")
    if env_root:
        candidates.append(Path(env_root).expanduser())
    which_flutter = shutil.which("flutter")
    if which_flutter:
        candidates.append(Path(which_flutter).resolve().parent.parent)
    candidates.append(Path.home() / "development" / "flutter")

    for candidate in candidates:
        engine_dir = (
            candidate / "bin" / "cache" / "flutter_web_sdk" / "lib" / "_engine" / "engine"
        )
        if engine_dir.is_dir():
            return candidate
    searched = ", ".join(str(path) for path in candidates)
    raise SystemExit(
        f"Unable to locate Flutter Web SDK engine sources. Searched: {searched}"
    )


def _parse_font_paths(flutter_root: Path, family_prefixes: tuple[str, ...]) -> list[str]:
    engine_dir = (
        flutter_root / "bin" / "cache" / "flutter_web_sdk" / "lib" / "_engine" / "engine"
    )
    fonts_dart = engine_dir / "canvaskit" / "fonts.dart"
    fallback_data_dart = engine_dir / "font_fallback_data.dart"

    roboto_match = _ROBOTO_PATTERN.search(fonts_dart.read_text(encoding="utf-8"))
    if roboto_match is None:
        raise SystemExit(f"Failed to parse Roboto woff2 path from {fonts_dart}")

    paths: list[str] = [roboto_match.group(1)]
    seen: set[str] = set(paths)

    fallback_source = fallback_data_dart.read_text(encoding="utf-8")
    for name, rel_url in _NOTO_FONT_PATTERN.findall(fallback_source):
        base_name = re.sub(r" \d+$", "", name)
        if base_name not in family_prefixes:
            continue
        if rel_url in seen:
            continue
        seen.add(rel_url)
        paths.append(rel_url)

    if len(paths) <= 1:
        raise SystemExit(
            f"No Noto fallback font URLs matched prefixes {family_prefixes} in {fallback_data_dart}"
        )
    return paths


def _download_one(rel_path: str, output_dir: Path) -> tuple[str, bool, int]:
    destination = output_dir / rel_path
    if destination.is_file() and destination.stat().st_size > 0:
        return rel_path, True, destination.stat().st_size

    destination.parent.mkdir(parents=True, exist_ok=True)
    url = FONT_CDN_BASE + rel_path
    last_error: Exception | None = None
    for attempt in range(_MAX_ATTEMPTS):
        tmp_path = destination.with_suffix(destination.suffix + ".tmp")
        try:
            request = urllib.request.Request(
                url,
                headers={"User-Agent": "SakuraMedia-WebFontMirror/1.0"},
            )
            with urllib.request.urlopen(request, timeout=_TIMEOUT_SECONDS) as response:
                data = response.read()
            if not data:
                raise ValueError("empty response body")
            tmp_path.write_bytes(data)
            tmp_path.replace(destination)
            return rel_path, False, len(data)
        except (urllib.error.URLError, TimeoutError, OSError, ValueError) as exc:
            tmp_path.unlink(missing_ok=True)
            last_error = exc
            if attempt < _MAX_ATTEMPTS - 1:
                time.sleep(1.5 * (attempt + 1))
    raise RuntimeError(f"Failed to download {url}: {last_error}")


def main() -> None:
    parser = argparse.ArgumentParser(
        description="Mirror Flutter Web fallback fonts locally."
    )
    parser.add_argument(
        "--output",
        required=True,
        help="Destination directory (e.g. build/web/fonts).",
    )
    parser.add_argument(
        "--flutter-root",
        default=None,
        help="Optional explicit Flutter SDK root path.",
    )
    parser.add_argument(
        "--families",
        nargs="+",
        default=list(DEFAULT_FAMILY_PREFIXES),
        help="Noto font family prefixes to mirror.",
    )
    args = parser.parse_args()

    flutter_root = _resolve_flutter_root(args.flutter_root)
    output_dir = Path(args.output).resolve()
    output_dir.mkdir(parents=True, exist_ok=True)

    rel_paths = _parse_font_paths(flutter_root, tuple(args.families))
    print(
        f"Mirroring {len(rel_paths)} font files from {flutter_root} -> {output_dir}"
    )

    downloaded = 0
    skipped = 0
    total_bytes = 0
    failures: list[str] = []

    with ThreadPoolExecutor(max_workers=_MAX_WORKERS) as executor:
        futures = {
            executor.submit(_download_one, rel_path, output_dir): rel_path
            for rel_path in rel_paths
        }
        for future in as_completed(futures):
            rel_path = futures[future]
            try:
                _, was_skipped, size = future.result()
                total_bytes += size
                if was_skipped:
                    skipped += 1
                else:
                    downloaded += 1
            except Exception as exc:
                failures.append(f"{rel_path}: {exc}")

    if failures:
        for failure in failures[:20]:
            print(f"ERROR: {failure}", file=sys.stderr)
        if len(failures) > 20:
            print(f"ERROR: ... and {len(failures) - 20} more failures", file=sys.stderr)
        raise SystemExit(1)

    total_mb = total_bytes / (1024 * 1024)
    print(
        f"Done: {downloaded} downloaded, {skipped} cached, total {total_mb:.2f} MiB."
    )


if __name__ == "__main__":
    main()
