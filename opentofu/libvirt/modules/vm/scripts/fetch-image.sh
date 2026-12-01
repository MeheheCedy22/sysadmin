#!/usr/bin/env bash
# Download a cloud image once, verify it against the SHA256SUMS/SHA512SUMS file
# published next to it and store it as qcow2. Handles plain .qcow2/.img images
# (Debian, Ubuntu, ...) and .tar.xz archives with a disk.raw inside (Kali).
#
# usage: fetch-image.sh <image-url> <output.qcow2>
set -euo pipefail

url="$1" out="$2"
file="${url##*/}"

if [[ -f "$out" ]]; then
  echo "Image already cached: $out"
  exit 0
fi

work="$out.tmp"
rm -rf "$work"
mkdir -p "$work"
trap 'rm -rf "$work"' EXIT

echo "Downloading $url ..."
curl -fL --progress-bar -o "$work/$file" "$url"

verified=""
for algo in sha256 sha512; do
  sums_file="${algo^^}SUMS"
  if curl -fsSL -o "$work/$sums_file" "${url%/*}/$sums_file"; then
    # entries look like "<hash>  <file>" or "<hash> *<file>"
    sum=$(awk -v f="$file" '$2 == f || $2 == "*" f { print $1 }' "$work/$sums_file")
    if [[ -n "$sum" ]]; then
      echo "$sum  $work/$file" | "${algo}sum" -c -
      verified=1
      break
    fi
  fi
done
if [[ -z "$verified" ]]; then
  echo "No checksum for $file found next to the image, refusing to use it" >&2
  exit 1
fi

case "$file" in
  *.tar.xz | *.tar.gz | *.tar)
    tar -xf "$work/$file" -C "$work"
    src=$(find "$work" -maxdepth 1 -type f \( -name '*.raw' -o -name '*.img' -o -name '*.qcow2' \) | head -n1)
    ;;
  *) src="$work/$file" ;;
esac

echo "Converting to qcow2 ..."
qemu-img convert -O qcow2 "$src" "$out.part"
mv "$out.part" "$out"
echo "Image ready: $out"
