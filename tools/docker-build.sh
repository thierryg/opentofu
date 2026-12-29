#!/usr/bin/env bash
# Build the PDFs in a container. Sources go in and PDFs come out through
# "docker cp", so it works on network file systems and with a remote daemon.
set -euo pipefail
image=${1:?image}; repo=$(cd "$(dirname "$0")/.." && pwd)
id=$(docker create -e SOURCE_DATE_EPOCH="${SOURCE_DATE_EPOCH:-}" "$image" sh -c '
  python3 tools/md2pdf.py --format handbook --output build/opentofu-handbook.pdf &&
  python3 tools/md2pdf.py --format slides --output build/opentofu-slides.pdf &&
  python3 tools/md2pdf.py --format slides --talk --output build/opentofu-talk.pdf')
trap 'docker rm -f "$id" >/dev/null' EXIT
tar -C "$repo" --exclude=book/other --exclude=book/orig -cf - book tools labs modules policies provider-hil/internal | docker cp - "$id:/course"
docker start -a "$id"
mkdir -p "$repo/build"
for name in handbook slides talk; do docker cp -q "$id:/course/build/opentofu-$name.pdf" "$repo/build/"; done
