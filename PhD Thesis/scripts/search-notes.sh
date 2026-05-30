#!/usr/bin/env bash
# search-notes.sh — vault/ 配下の文献ノートをキーワード横断検索
#
# 使い方:
#   ./scripts/search-notes.sh "phonological loop" "Baddeley"
#
# 動作:
#   * 引数で渡された各キーワード(大小無視・部分一致)を AND 条件で
#     vault/ 内の .md ファイル本文 + フロントマターに対して検索
#   * マッチした各ファイルについて、citekey(=ファイル名)・title・
#     マッチ行を整形して標準出力に出す
#
# 依存: bash, grep (BSD/GNU どちらでも可)

set -euo pipefail

# Cowork サンドボックスのマウントパスを自動解決(シンボリックリンク不要)
VAULT="$(find /sessions/*/mnt/Zotero -maxdepth 0 -type d 2>/dev/null | head -1 || true)"

if [ -z "$VAULT" ] || [ ! -d "$VAULT" ]; then
  echo "ERROR: Zotero vault が見つかりません。Cowork プロジェクトに Zotero フォルダを追加しているか確認してください。" >&2
  exit 1
fi

if [ "$#" -lt 1 ]; then
  echo "Usage: $(basename "$0") <keyword> [keyword ...]" >&2
  echo "  例: $(basename \"$0\") \"phonological loop\" \"Baddeley\"" >&2
  exit 2
fi

# 候補ファイル一覧(.md のみ)
mapfile -t ALL_NOTES < <(find "$VAULT" -type f -name "*.md" 2>/dev/null | sort)

if [ "${#ALL_NOTES[@]}" -eq 0 ]; then
  echo "WARN: vault/ 配下に .md ノートが見つかりませんでした。" >&2
  exit 0
fi

# 各キーワードで AND フィルタリング
CANDIDATES=("${ALL_NOTES[@]}")
for kw in "$@"; do
  TMP=()
  for f in "${CANDIDATES[@]}"; do
    if grep -qiF -- "$kw" "$f" 2>/dev/null; then
      TMP+=("$f")
    fi
  done
  CANDIDATES=("${TMP[@]}")
  if [ "${#CANDIDATES[@]}" -eq 0 ]; then
    break
  fi
done

if [ "${#CANDIDATES[@]}" -eq 0 ]; then
  echo "(該当ノートなし: $* )"
  exit 0
fi

echo "## Search result for: $*"
echo ""
for f in "${CANDIDATES[@]}"; do
  base="$(basename "$f" .md)"   # citekey 想定
  # title はフロントマターの title: もしくは最初の H1 から拾う
  title="$(awk '
    /^---[[:space:]]*$/ { fm = !fm; next }
    fm && /^title:[[:space:]]*/ {
      sub(/^title:[[:space:]]*/, "")
      gsub(/^["'\'']|["'\'']$/, "")
      print; exit
    }
    !fm && /^# / { sub(/^# /, ""); print; exit }
  ' "$f")"
  if [ -z "$title" ]; then title="(no title)"; fi

  printf -- "- **%s** — %s\n" "$base" "$title"
  # マッチ行(各キーワード最初の 1 行ずつ)
  for kw in "$@"; do
    line="$(grep -inF -m1 -- "$kw" "$f" 2>/dev/null || true)"
    if [ -n "$line" ]; then
      # ファイルが長いとうるさいので 160 文字で切る
      printf '    > [%s] %s\n' "$kw" "$(echo "$line" | cut -c1-160)"
    fi
  done
done
