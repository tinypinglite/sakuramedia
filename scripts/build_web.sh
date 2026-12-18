#!/usr/bin/env bash
set -euo pipefail

ARCHIVE_PATH=""
BUILD_ARGS=()

while [[ $# -gt 0 ]]; do
  case "$1" in
    --archive)
      ARCHIVE_PATH="$2"
      shift 2
      ;;
    --archive=*)
      ARCHIVE_PATH="${1#*=}"
      shift
      ;;
    --build-name|--build-number)
      BUILD_ARGS+=("$1" "$2")
      shift 2
      ;;
    --build-name=*|--build-number=*)
      BUILD_ARGS+=("$1")
      shift
      ;;
    *)
      echo "Unknown argument: $1" >&2
      exit 2
      ;;
  esac
done

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "${SCRIPT_DIR}/.." && pwd)"
WEB_OUT="${REPO_ROOT}/build/web"

cd "${REPO_ROOT}"
flutter pub get
flutter gen-l10n
flutter build web --release \
  --no-web-resources-cdn \
  --no-wasm-dry-run \
  --base-href / \
  ${BUILD_ARGS[@]+"${BUILD_ARGS[@]}"}

# Remove debug symbol maps, stale demo assets, and Flutter's build marker.
find "${WEB_OUT}/canvaskit" -name '*.symbols' -delete 2>/dev/null || true
rm -rf "${WEB_OUT}/demo-assets"
rm -f "${WEB_OUT}/.last_build_id"

# Remove Skwasm / Wimp / WebParagraph runtimes when buildConfig only targets JS CanvasKit.
if ! grep -q '"renderer":"skwasm"' "${WEB_OUT}/flutter_bootstrap.js" && \
   ! grep -q '"renderer": "skwasm"' "${WEB_OUT}/flutter_bootstrap.js"; then
  rm -f "${WEB_OUT}/canvaskit"/skwasm* "${WEB_OUT}/canvaskit"/wimp*
  rm -rf "${WEB_OUT}/canvaskit/webparagraph"
fi

# Mirror Roboto + CJK + Symbols/Emoji fallback slices locally for offline/self-hosted use.
python3 "${SCRIPT_DIR}/fetch_web_fonts.py" --output "${WEB_OUT}/fonts"

# Enable self-hosted font fallback only after the mirrored fonts directory is populated,
# keeping `flutter run -d chrome` and unmirrored builds working against the default CDN.
python3 - "${WEB_OUT}/flutter_bootstrap.js" <<'PY'
import sys
from pathlib import Path

bootstrap_path = Path(sys.argv[1])
source = bootstrap_path.read_text(encoding="utf-8")
needle = "_flutter.loader.load();"
replacement = """_flutter.loader.load({
  config: {
    fontFallbackBaseUrl: '/fonts/',
  },
});"""
if needle not in source:
    raise SystemExit(f"Expected {needle!r} in {bootstrap_path}, refusing to skip fontFallbackBaseUrl patch.")
bootstrap_path.write_text(source.replace(needle, replacement, 1), encoding="utf-8")
PY

# Pre-compress text, font, and wasm assets (>= 1 KiB) so FastAPI can serve sibling .gz files
# without enabling a global GZipMiddleware.
find "${WEB_OUT}" -type f \
  \( -name '*.js' -o -name '*.wasm' -o -name '*.json' -o -name '*.html' -o -name '*.css' -o -name '*.svg' -o -name '*.ttf' -o -name '*.otf' \) \
  -size +1023c \
  ! -name '*.gz' \
  -exec gzip -9 -k -f {} +

echo "Built web bundle size:"
du -sh "${WEB_OUT}" "${WEB_OUT}"/*

if [[ -n "${ARCHIVE_PATH}" ]]; then
  ARCHIVE_ABS="$(python3 -c 'import os,sys; print(os.path.abspath(sys.argv[1]))' "${ARCHIVE_PATH}")"
  mkdir -p "$(dirname "${ARCHIVE_ABS}")"
  rm -f "${ARCHIVE_ABS}" "${ARCHIVE_ABS}.sha256"
  tar -C "${WEB_OUT}" -czf "${ARCHIVE_ABS}" .
  if command -v sha256sum >/dev/null 2>&1; then
    (cd "$(dirname "${ARCHIVE_ABS}")" && sha256sum "$(basename "${ARCHIVE_ABS}")" > "$(basename "${ARCHIVE_ABS}").sha256")
  else
    (cd "$(dirname "${ARCHIVE_ABS}")" && shasum -a 256 "$(basename "${ARCHIVE_ABS}")" > "$(basename "${ARCHIVE_ABS}").sha256")
  fi
  echo "Created archive: ${ARCHIVE_ABS}"
  cat "${ARCHIVE_ABS}.sha256"
fi
