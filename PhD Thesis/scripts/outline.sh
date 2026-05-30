#!/usr/bin/env bash
# outline.sh — tex/ 配下の LaTeX ソースから章・節構造を抽出
#
# 使い方:
#   ./scripts/outline.sh                       # 全 .tex を走査してツリー表示
#   ./scripts/outline.sh path/to/chapter.tex   # 特定ファイルのみ
#   ./scripts/outline.sh --flat                # ファイル単位の区切りを入れず一覧で
#   ./scripts/outline.sh --depth section       # section 以下の深さは出さない
#
# 出力フォーマット(例):
#   [CH] intro.tex:5     Introduction
#     [S] intro.tex:32   Background
#       [SS] intro.tex:88  Working memory
#     [S] intro.tex:140  Research questions
#
# 拾うコマンド: \chapter / \section / \subsection / \subsubsection / \paragraph
# (それぞれ * 付きも対応)

set -euo pipefail

# Cowork サンドボックスのマウントパスを自動解決(シンボリックリンク不要)
TEX="$(find /sessions/*/mnt/Thesis_PhD -maxdepth 0 -type d 2>/dev/null | head -1 || true)"

depth_limit="paragraph"
flat=0
specific=""

while [ "$#" -gt 0 ]; do
  case "$1" in
    --flat) flat=1; shift;;
    --depth) depth_limit="$2"; shift 2;;
    -h|--help) sed -n '2,18p' "$0"; exit 0;;
    *) specific="$1"; shift;;
  esac
done

if [ -z "$TEX" ] || [ ! -d "$TEX" ]; then
  echo "ERROR: Thesis_PhD が見つかりません。Cowork プロジェクトに Thesis_PhD フォルダを追加しているか確認してください。" >&2
  exit 1
fi

# 深さフィルタ
depth_ok() {
  local cmd="$1"
  case "$depth_limit" in
    chapter)        [ "$cmd" = "chapter" ] ;;
    section)        [ "$cmd" = "chapter" ] || [ "$cmd" = "section" ] ;;
    subsection)     [ "$cmd" = "chapter" ] || [ "$cmd" = "section" ] || [ "$cmd" = "subsection" ] ;;
    subsubsection)  [ "$cmd" = "chapter" ] || [ "$cmd" = "section" ] || [ "$cmd" = "subsection" ] || [ "$cmd" = "subsubsection" ] ;;
    paragraph|*)    return 0 ;;
  esac
}

prefix_for() {
  case "$1" in
    chapter)        echo "[CH]" ;;
    section)        echo "  [S]" ;;
    subsection)     echo "    [SS]" ;;
    subsubsection)  echo "      [SSS]" ;;
    paragraph)      echo "        [P]" ;;
  esac
}

# 対象ファイル列挙
if [ -n "$specific" ]; then
  if [ -f "$specific" ]; then
    FILES=("$specific")
  elif [ -f "$TEX/$specific" ]; then
    FILES=("$TEX/$specific")
  else
    echo "ERROR: ファイルが見つかりません: $specific" >&2
    exit 1
  fi
else
  mapfile -t FILES < <(find "$TEX" -type f -name "*.tex" 2>/dev/null | sort)
fi

if [ "${#FILES[@]}" -eq 0 ]; then
  echo "(.tex ファイルが見つかりませんでした)"
  exit 0
fi

for f in "${FILES[@]}"; do
  rel="${f#"$TEX"/}"
  if [ "$flat" -eq 0 ] && [ -z "$specific" ]; then
    echo ""
    echo "## $rel"
  fi
  # grep で見出し行を拾う。\command{...} の中身を抜き出す
  grep -nE '^\s*\\(chapter|section|subsection|subsubsection|paragraph)\*?\{' "$f" 2>/dev/null \
  | while IFS=: read -r lineno rest; do
      # コマンド名を抽出
      cmd=$(echo "$rest" | sed -E 's/^[[:space:]]*\\([a-z]+)\*?\{.*/\1/')
      if depth_ok "$cmd"; then
        # 引数(タイトル)を抽出。短いオプション [..] があれば飛ばす。
        title=$(echo "$rest" | sed -E 's/^[[:space:]]*\\[a-z]+\*?(\[[^]]*\])?\{([^}]*)\}.*/\2/')
        printf "%s %s:%s\t%s\n" "$(prefix_for "$cmd")" "$rel" "$lineno" "$title"
      fi
    done
done
