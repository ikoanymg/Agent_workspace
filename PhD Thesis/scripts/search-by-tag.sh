#!/usr/bin/env bash
# search-by-tag.sh — Obsidian タグで文献ノートを絞り込む
#
# 使い方:
#   ./scripts/search-by-tag.sh wm-capacity
#   ./scripts/search-by-tag.sh wm-capacity executive-function   # 複数 = AND
#
# 認識するタグ表記:
#   1) YAML frontmatter の tags フィールド
#        tags: [wm-capacity, executive-function]
#        tags:
#          - wm-capacity
#          - executive-function
#   2) 本文中の #wm-capacity 形式
#
# 依存: bash, grep, awk

set -euo pipefail

# Cowork サンドボックスのマウントパスを自動解決(シンボリックリンク不要)
VAULT="$(find /sessions/*/mnt/Zotero -maxdepth 0 -type d 2>/dev/null | head -1 || true)"

if [ -z "$VAULT" ] || [ ! -d "$VAULT" ]; then
  echo "ERROR: Zotero vault が見つかりません。Cowork プロジェクトに Zotero フォルダを追加しているか確認してください。" >&2
  exit 1
fi

if [ "$#" -lt 1 ]; then
  echo "Usage: $(basename "$0") <tag> [tag ...]" >&2
  exit 2
fi

# 与えられたタグについて、そのタグを含むノートのパス一覧を出力する関数
files_with_tag() {
  local tag="$1"
  # 先頭の # を許容
  tag="${tag#\#}"
  # YAML 内 tags、本文 #tag のどちらでもマッチ
  grep -rilE "(^[[:space:]]*-[[:space:]]*${tag}[[:space:]]*$)|(^tags:[[:space:]]*.*\\b${tag}\\b)|(#${tag}\\b)" \
       --include="*.md" "$VAULT" 2>/dev/null || true
}

# 1つ目で初期化、以後 AND
mapfile -t CANDIDATES < <(files_with_tag "$1" | sort -u)
shift

while [ "$#" -gt 0 ] && [ "${#CANDIDATES[@]}" -gt 0 ]; do
  mapfile -t NEXT < <(files_with_tag "$1" | sort -u)
  TMP=()
  for f in "${CANDIDATES[@]}"; do
    for g in "${NEXT[@]}"; do
      if [ "$f" = "$g" ]; then TMP+=("$f"); break; fi
    done
  done
  CANDIDATES=("${TMP[@]}")
  shift
done

if [ "${#CANDIDATES[@]}" -eq 0 ]; then
  echo "(該当ノートなし)"
  exit 0
fi

echo "## Notes tagged with: $(echo "$@" | tr ' ' ',')"
echo ""
for f in "${CANDIDATES[@]}"; do
  base="$(basename "$f" .md)"
  title="$(awk '
    /^---[[:space:]]*$/ { fm = !fm; next }
    fm && /^title:[[:space:]]*/ { sub(/^title:[[:space:]]*/, ""); gsub(/^["'\'']|["'\'']$/, ""); print; exit }
    !fm && /^# / { sub(/^# /, ""); print; exit }
  ' "$f")"
  if [ -z "$title" ]; then title="(no title)"; fi
  printf -- "- **%s** — %s\n" "$base" "$title"
done
