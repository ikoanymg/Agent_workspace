#!/usr/bin/env bash
# git-log.sh — LaTeX プロジェクトの直近コミット履歴を表示する
# CLAUDE.md のセッション開始ルーティンから呼び出す想定

set -euo pipefail

N=${1:-15}   # 表示件数。引数で上書き可能(例: ./git-log.sh 30)

# tex/ シンボリックリンクの実体パスを解決する
SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
WORKSPACE_DIR="$(dirname "$SCRIPT_DIR")"
TEX_LINK="$WORKSPACE_DIR/tex"

# シンボリックリンクが解決できる場合はそちらを優先
if [ -d "$TEX_LINK" ]; then
    REPO=$(cd "$TEX_LINK" && pwd -P)
else
    # bash サンドボックス内ではマウントパスをグロブで検索
    REPO=$(find /sessions/*/mnt/Thesis_PhD -maxdepth 0 -type d 2>/dev/null | head -1 || true)
fi

if [ -z "${REPO:-}" ] || [ ! -d "$REPO/.git" ]; then
    echo "ERROR: LaTeX git リポジトリが見つかりません。" >&2
    echo "  確認済みパス: $TEX_LINK" >&2
    exit 1
fi

echo "=== LaTeX repo: $REPO ==="
echo "=== 直近 $N コミット ==="
git -C "$REPO" log --oneline --decorate -"$N"
echo ""
echo "=== 最終コミット詳細 ==="
git -C "$REPO" show --stat --format="%H%n%ai%n%s%n%b" HEAD | head -20
