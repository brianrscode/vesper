#!/usr/bin/env bash
# Miniaturas del selector de wallpapers.
#   thumbs.sh list DIR CACHE      -> "ruta<TAB>miniatura" por imagen (miniatura vacía si falta)
#   thumbs.sh generate DIR CACHE  -> crea con vipsthumbnail las miniaturas que falten o estén viejas
set -u
mode=${1:-} dir=${2:-} cache=${3:-}
[ -n "$dir" ] && [ -n "$cache" ] && [ -d "$dir" ] || exit 0

images() {
    find "$dir" -maxdepth 1 -type f \( -iname '*.jpg' -o -iname '*.jpeg' -o -iname '*.png' \
        -o -iname '*.webp' -o -iname '*.bmp' -o -iname '*.gif' -o -iname '*.avif' \) \
        -printf '%f\n' | sort -f
}

fresh() { [ -s "$cache/$1.jpg" ] && [ "$cache/$1.jpg" -nt "$dir/$1" ]; }

case $mode in
    list)
        images | while IFS= read -r name; do
            if fresh "$name"; then printf '%s\t%s\n' "$dir/$name" "$cache/$name.jpg"
            else printf '%s\t\n' "$dir/$name"; fi
        done
        ;;
    generate)
        mkdir -p "$cache"
        images | while IFS= read -r name; do
            fresh "$name" || printf '%s\0' "$name"
        done | xargs -0 -r -P "$(nproc)" -I{} \
            vipsthumbnail "$dir/{}" -s 480x270 -m centre --path="$cache/{}.jpg[Q=82,strip]" 2>/dev/null
        exit 0
        ;;
esac
