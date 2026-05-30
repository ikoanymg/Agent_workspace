#!/usr/bin/env bash
# ai-context.sh — 「この段落に合う文献は?」を AI に投げるための文脈バンドルを生成
#
# 使い方:
#   echo "Working memory capacity is..." | ./scripts/ai-context.sh
#   pbpaste | ./scripts/ai-context.sh                       # クリップボードの段落を渡す
#   ./scripts/ai-context.sh -k "phonological loop" "Baddeley"  # キーワード直指定
#   ./scripts/ai-context.sh tex/chapters/intro.tex          # tex 内の指定ファイル全体を文脈として使う
#
# 出力:
#   * 段落(または入力)を冒頭に
#   * 関連が見込まれる citekey 候補と、各ノートの簡易要約
#   * AI に投げるためのプロンプト雛形
#
# AI に渡す前提:
#   * このスクリプトは AI を呼びません。出力をクリップボード等にコピーし、
#     Cowork / Claude Code などの AI に貼り付けて使うことを想定。

set -euo pipefail

# Cowork サンドボックスのマウントパスを自動解決(シンボリックリンク不要)
VAULT="$(find /sessions/*/mnt/Zotero -maxdepth 0 -type d 2>/dev/null | head -1 || true)"

# 入力モード
mode="stdin"
manual_keywords=()
input_text=""

if [ "$#" -gt 0 ] && [ "$1" = "-k" ]; then
  shift
  mode="keywords"
  manual_keywords=("$@")
elif [ "$#" -gt 0 ] && [ -f "$1" ]; then
  mode="file"
  input_text="$(cat "$1")"
elif [ "$#" -gt 0 ]; then
  mode="argv"
  input_text="$*"
else
  # stdin
  if [ -t 0 ]; then
    echo "Usage:" >&2
    echo "  echo '<paragraph>' | $(basename "$0")" >&2
    echo "  $(basename "$0") <path/to/file.tex>" >&2
    echo "  $(basename "$0") -k <kw1> [kw2 ...]" >&2
    exit 2
  fi
  input_text="$(cat)"
fi

# --- キーワード抽出(ナイーブ: 4文字以上の大文字始まり語 + よく使う頻出表現を除外) ---
extract_keywords() {
  local txt="$1"
  echo "$txt" \
    | tr -c "[:alnum:][:space:]-'" ' ' \
    | tr '[:upper:]' '[:lower:]' \
    | tr -s ' ' '\n' \
    | awk 'length($0) >= 5 && $0 !~ /^(which|where|there|these|those|their|because|however|therefore|although|study|studies|research|paper|model|effect|result|results)$/' \
    | sort | uniq -c | sort -rn | awk '{print $2}' | head -n 8
}

if [ "${#manual_keywords[@]}" -eq 0 ]; then
  mapfile -t manual_keywords < <(extract_keywords "$input_text")
fi

# --- 候補ノートを引く(search-notes.sh と同様のロジックを軽量化) ---
if [ -z "$VAULT" ] || [ ! -d "$VAULT" ]; then
  echo "ERROR: Zotero vault が見つかりません。Cowork プロジェクトに Zotero フォルダを追加しているか確認してください。" >&2
  exit 1
fi

mapfile -t ALL_NOTES < <(find "$VAULT" -type f -name "*.md" 2>/dev/null)

# 各キーワードで OR にマッチするノート + マッチ回数でランク付け
declare -A HITS=()
for f in "${ALL_NOTES[@]}"; do
  count=0
  for kw in "${manual_keywords[@]}"; do
    [ -z "$kw" ] && continue
    if grep -qiF -- "$kw" "$f" 2>/dev/null; then
      count=$((count + 1))
    fi
  done
  if [ "$count" -gt 0 ]; then
    HITS["$f"]=$count
  fi
done

# 上位 8 件をスコア降順で
mapfile -t TOP < <(for f in "${!HITS[@]}"; do printf "%d\t%s\n" "${HITS[$f]}" "$f"; done | sort -k1,1rn | head -n 8 | cut -f2)

# --- 出力 ---
cat <<EOF
# AI Context Bundle
## 入力(段落/文脈)
$( [ "$mode" = "keywords" ] && echo "(キーワードのみ: ${manual_keywords[*]})" || printf '%s\n' "$input_text" )

## 抽出キーワード
$(printf '%s\n' "${manual_keywords[@]}" | sed 's/^/- /')

## 候補ノート(マッチ回数の多い順 / 上位 8 件)
EOF

if [ "${#TOP[@]}" -eq 0 ]; then
  echo "(該当ノートなし: キーワード調整 or タグ検索を併用してください)"
else
  for f in "${TOP[@]}"; do
    base="$(basename "$f" .md)"
    score="${HITS[$f]}"
    title="$(awk '
      /^---[[:space:]]*$/ { fm = !fm; next }
      fm && /^title:[[:space:]]*/ { sub(/^title:[[:space:]]*/, ""); gsub(/^["'\'']|["'\'']$/, ""); print; exit }
      !fm && /^# / { sub(/^# /, ""); print; exit }
    ' "$f")"
    if [ -z "$title" ]; then title="(no title)"; fi
    # フロントマター直後の最初の 3 行(空でない)を抜粋
    snippet="$(awk '
      BEGIN { fm=0; body=0 }
      /^---[[:space:]]*$/ { fm = !fm; next }
      !fm { if ($0 ~ /^# /) next; if (NF==0) next; print; n++; if (n>=3) exit }
    ' "$f")"
    echo ""
    echo "### \\cite{$base} (score=$score) — $title"
    echo "$snippet" | sed 's/^/> /'
  done
fi

cat <<'EOF'

## Claude への依頼テンプレート(コピペ用)
上記「候補ノート」のうち、入力段落の主張を支持または対比するために本当に適切な
ものだけを選び、以下の形式で回答してください:

| citekey | 採否 | 根拠(ノートからの引用や主張) | 推奨される LaTeX 引用形式 |
|---|---|---|---|

その後、tex/references.bib に該当 citekey が存在することを確認した結果を一行で記してください。
存在しない場合は「Zotero から再エクスポートが必要」と明記してください。
EOF
