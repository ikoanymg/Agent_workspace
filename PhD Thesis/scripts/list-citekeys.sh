#!/usr/bin/env bash
# list-citekeys.sh — vault 内の citekey(=ファイル名)一覧 + bib との突合
#
# 使い方:
#   ./scripts/list-citekeys.sh                  # 全 citekey を列挙
#   ./scripts/list-citekeys.sh --orphans        # bib に無い citekey のみ列挙
#   ./scripts/list-citekeys.sh --missing-notes  # bib にはあるが note が無い citekey のみ列挙
#
# bib ファイルは tex/ 配下の *.bib を全部見る。

set -euo pipefail

# Cowork サンドボックスのマウントパスを自動解決(シンボリックリンク不要)
VAULT="$(find /sessions/*/mnt/Zotero -maxdepth 0 -type d 2>/dev/null | head -1 || true)"
TEX="$(find /sessions/*/mnt/Thesis_PhD -maxdepth 0 -type d 2>/dev/null | head -1 || true)"

mode="${1:-list}"

if [ -z "$VAULT" ] || [ ! -d "$VAULT" ]; then
  echo "ERROR: Zotero vault が見つかりません。Cowork プロジェクトに Zotero フォルダを追加しているか確認してください。" >&2; exit 1
fi

mapfile -t NOTE_KEYS < <(find "$VAULT" -type f -name "*.md" -exec basename {} .md \; | sort -u)

# bib 内の citekey を抽出
BIB_KEYS=()
if [ -n "$TEX" ] && [ -d "$TEX" ]; then
  while IFS= read -r line; do
    BIB_KEYS+=("$line")
  done < <(find "$TEX" -type f -name "*.bib" 2>/dev/null \
            | xargs grep -hoE '^@[A-Za-z]+\{[^,]+,' 2>/dev/null \
            | sed -E 's/^@[A-Za-z]+\{([^,]+),/\1/' \
            | sort -u)
fi

case "$mode" in
  list|"")
    echo "## Notes citekeys (${#NOTE_KEYS[@]})"
    printf '%s\n' "${NOTE_KEYS[@]}"
    ;;
  --orphans)
    echo "## Notes without bib entry (orphan notes)"
    for k in "${NOTE_KEYS[@]}"; do
      hit=0
      for b in "${BIB_KEYS[@]:-}"; do [ "$k" = "$b" ] && hit=1 && break; done
      [ "$hit" -eq 0 ] && echo "$k"
    done
    ;;
  --missing-notes)
    echo "## Bib entries without literature note"
    for b in "${BIB_KEYS[@]:-}"; do
      hit=0
      for k in "${NOTE_KEYS[@]:-}"; do [ "$k" = "$b" ] && hit=1 && break; done
      [ "$hit" -eq 0 ] && echo "$b"
    done
    ;;
  -h|--help)
    sed -n '2,12p' "$0"
    ;;
  *)
    echo "Unknown option: $mode" >&2
    exit 2
    ;;
esac
