#!/usr/bin/env python3
"""Download and subset IBM Plex Sans SC v1.1.0 for SakuraMedia Web UI.

Outputs 3 static weights (400/500/600) renamed to ``SakuraWebSans`` to comply
with SIL OFL 1.1 Reserved Font Name ("Plex") requirements for modified fonts.
Run via:
  uvx --from 'fonttools[woff]' python3 scripts/build_web_ui_fonts.py
"""

from __future__ import annotations

import argparse
from concurrent.futures import ProcessPoolExecutor
import json
import re
import tempfile
import urllib.request
from pathlib import Path

from fontTools import subset
from fontTools.ttLib import TTFont

JSDELIVR_BASE = (
    "https://cdn.jsdelivr.net/npm/@ibm/plex-sans-sc@1.1.0/fonts/complete/woff2/hinted"
)
FAMILY_NAME = "SakuraWebSans"
FONT_VERSION = "1.1.0"
WEIGHT_SPECS = (
    ("IBMPlexSansSC-Regular.woff2", "sakura-sans-regular.woff2", "Regular", 400),
    ("IBMPlexSansSC-Medium.woff2", "sakura-sans-medium.woff2", "Medium", 500),
    ("IBMPlexSansSC-SemiBold.woff2", "sakura-sans-semibold.woff2", "SemiBold", 600),
)
LICENSE_FILE = "license.txt"
OUTPUT_LICENSE_FILE = "OFL-1.1.txt"
PROVENANCE_NOTE = (
    "SakuraWebSans is a web-subsetted derivative of IBM Plex Sans SC v1.1.0 "
    "(Regular, Medium, SemiBold), renamed to remove the Reserved Font Name "
    '"Plex" in accordance with the SIL Open Font License, Version 1.1.\n\n'
)

_UNICODE_RANGES = (
    (0x0020, 0x007E),  # Printable ASCII
    (0x00A0, 0x00FF),  # Latin-1 Supplement
    (0x2000, 0x206F),  # General Punctuation
    (0x2190, 0x21FF),  # Arrows
    (0x3000, 0x303F),  # CJK Symbols & Punctuation
    (0x3040, 0x30FF),  # Hiragana & Katakana
    (0xFF00, 0xFFEF),  # Halfwidth and Fullwidth Forms
)

_STRING_LITERAL_PATTERN = re.compile(
    r"""(?:'([^'\\]*(?:\\.[^'\\]*)*)'|"([^"\\]*(?:\\.[^"\\]*)*)")"""
)


def _download_bytes(url: str) -> bytes:
    request = urllib.request.Request(
        url,
        headers={"User-Agent": "SakuraMedia-WebFontBuilder/1.0"},
    )
    with urllib.request.urlopen(request, timeout=60) as response:
        data = response.read()
    if not data:
        raise ValueError(f"Empty response from {url}")
    return data


def _collect_arb_chars(arb_path: Path) -> set[int]:
    data = json.loads(arb_path.read_text(encoding="utf-8"))
    chars: set[int] = set()
    for key, value in data.items():
        if key.startswith("@") or not isinstance(value, str):
            continue
        chars.update(ord(ch) for ch in value if ord(ch) >= 0x20)
    return chars


def _collect_demo_chars(demo_dir: Path) -> set[int]:
    chars: set[int] = set()
    if not demo_dir.is_dir():
        return chars
    for dart_file in demo_dir.rglob("*.dart"):
        source = dart_file.read_text(encoding="utf-8")
        for single, double in _STRING_LITERAL_PATTERN.findall(source):
            text = single or double
            chars.update(ord(ch) for ch in text if ord(ch) >= 0x20)
    return chars


def _collect_gb2312_level1() -> set[int]:
    chars: set[int] = set()
    for b1 in range(0xB0, 0xD8):
        for b2 in range(0xA1, 0xFF):
            if b1 == 0xD7 and b2 >= 0xFA:
                continue
            try:
                ch = bytes((b1, b2)).decode("gb2312")
            except UnicodeDecodeError:
                continue
            chars.add(ord(ch))
    return chars


def build_target_unicodes(repo_root: Path) -> set[int]:
    unicodes: set[int] = set()
    for start, end in _UNICODE_RANGES:
        unicodes.update(range(start, end + 1))
    unicodes.update(_collect_gb2312_level1())
    for arb_name in ("app_zh.arb", "app_en.arb"):
        arb_path = repo_root / "lib" / "l10n" / arb_name
        unicodes.update(_collect_arb_chars(arb_path))
    unicodes.update(_collect_demo_chars(repo_root / "lib" / "app" / "demo"))
    return unicodes


def _rewrite_name_table(font: TTFont, style: str) -> None:
    """Rename font family records to remove IBM's Reserved Font Name 'Plex'."""
    replacements = {
        1: FAMILY_NAME,
        2: style,
        3: f"{FAMILY_NAME}-{style}-{FONT_VERSION}",
        4: f"{FAMILY_NAME} {style}",
        6: f"{FAMILY_NAME}-{style}",
        16: FAMILY_NAME,
        17: style,
    }
    name_table = font["name"]
    existing_keys = {
        (rec.platformID, rec.platEncID, rec.langID) for rec in name_table.names
    }
    for name_id, value in replacements.items():
        matching = [rec for rec in name_table.names if rec.nameID == name_id]
        if matching:
            for rec in matching:
                name_table.setName(
                    value, name_id, rec.platformID, rec.platEncID, rec.langID
                )
        else:
            for platform_id, enc_id, lang_id in existing_keys:
                name_table.setName(value, name_id, platform_id, enc_id, lang_id)

    for rec in name_table.names:
        if rec.nameID in (0, 7, 13, 14):
            continue
        decoded = rec.toUnicode()
        if "plex" in decoded.lower():
            raise RuntimeError(
                f"Reserved name 'Plex' still present in nameID={rec.nameID}: {decoded!r}"
            )


def _subset_font(
    src_path: Path,
    dst_path: Path,
    unicodes: set[int],
    style: str,
    expected_weight: int,
) -> int:
    font = TTFont(src_path)
    options = subset.Options()
    options.flavor = "woff2"
    options.hinting = True
    options.layout_features = ["kern", "liga", "calt", "ccmp", "locl", "tnum", "pnum"]
    options.drop_tables += ["vhea", "vmtx", "meta"]
    options.name_IDs = [0, 1, 2, 3, 4, 5, 6, 7, 13, 14, 16, 17]
    options.name_legacy = False
    options.name_languages = [0x0409]
    options.notdef_outline = True

    subsetter = subset.Subsetter(options=options)
    subsetter.populate(unicodes=unicodes)
    subsetter.subset(font)

    _rewrite_name_table(font, style)

    weight_class = font["OS/2"].usWeightClass
    if weight_class != expected_weight:
        raise RuntimeError(
            f"{dst_path.name}: expected OS/2.usWeightClass={expected_weight}, got {weight_class}"
        )

    font.save(dst_path)
    return dst_path.stat().st_size


def _build_one_weight(
    spec: tuple[str, str, str, int],
    tmp_dir: str,
    output_dir: Path,
    unicodes: set[int],
) -> tuple[Path, int, int]:
    src_name, dst_name, style, weight = spec
    src_url = f"{JSDELIVR_BASE}/{src_name}"
    src_path = Path(tmp_dir) / src_name
    print(f"Downloading {src_url} ...", flush=True)
    src_path.write_bytes(_download_bytes(src_url))

    dst_path = output_dir / dst_name
    size = _subset_font(src_path, dst_path, unicodes, style, weight)
    return dst_path, size, weight


def main() -> None:
    parser = argparse.ArgumentParser(
        description="Build subsetted SakuraWebSans WOFF2 files from IBM Plex Sans SC."
    )
    parser.add_argument(
        "--output",
        default=None,
        help="Destination directory (defaults to <repo>/web/fonts/ui).",
    )
    args = parser.parse_args()

    repo_root = Path(__file__).resolve().parent.parent
    output_dir = (
        Path(args.output).resolve()
        if args.output
        else repo_root / "web" / "fonts" / "ui"
    )
    output_dir.mkdir(parents=True, exist_ok=True)

    unicodes = build_target_unicodes(repo_root)
    print(f"Target Unicode code points: {len(unicodes)}", flush=True)

    total_bytes = 0
    with tempfile.TemporaryDirectory(prefix="sakura-web-fonts-") as tmp_dir:
        license_text = _download_bytes(f"{JSDELIVR_BASE}/{LICENSE_FILE}").decode(
            "utf-8"
        )
        (output_dir / OUTPUT_LICENSE_FILE).write_text(
            PROVENANCE_NOTE + license_text,
            encoding="utf-8",
        )

        with ProcessPoolExecutor(max_workers=len(WEIGHT_SPECS)) as executor:
            futures = [
                executor.submit(_build_one_weight, spec, tmp_dir, output_dir, unicodes)
                for spec in WEIGHT_SPECS
            ]
            for future in futures:
                dst_path, size, weight = future.result()
                total_bytes += size
                print(
                    f"Wrote {dst_path} ({size / 1024:.1f} KiB, weight={weight})",
                    flush=True,
                )

    print(
        f"Total subsetted UI font size: {total_bytes / (1024 * 1024):.2f} MiB",
        flush=True,
    )


if __name__ == "__main__":
    main()
