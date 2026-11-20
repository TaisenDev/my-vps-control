#!/usr/bin/env bash
set -euo pipefail

export THEOS="${THEOS:?Indica la ruta de Theos en THEOS}"
THEOS="$(cd "$THEOS" && pwd)"
source_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cache_dir="${XDG_CACHE_HOME:-$HOME/.cache}"
mkdir -p "$cache_dir" "$source_dir/artifacts"
stage_dir="$(mktemp -d "$cache_dir/my-vps-control.XXXXXXXX")"
trap 'rm -rf -- "$stage_dir"' EXIT

tar -C "$source_dir" --exclude='./artifacts' --exclude='./packages' --exclude='./.theos' -cf - . \
    | tar -C "$stage_dir" -xf -
make -C "$stage_dir" package FINALPACKAGE=1

packages=("$stage_dir"/packages/com.taisendev.myvpscontrol_*.deb)
if [[ ! -f "${packages[0]}" ]]; then
    printf 'No se encontró el paquete de VPS Control.\n' >&2
    exit 1
fi
for package in "${packages[@]}"; do
    cp -- "$package" "$source_dir/artifacts/"
    printf '%s\n' "$source_dir/artifacts/${package##*/}"
done
