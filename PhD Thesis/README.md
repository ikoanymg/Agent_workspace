# PhD Thesis Hub

LaTeX 本文(Zotero/BibTeX による参照管理付き)と Obsidian の文献ノートを **シンボリックリンクで同居させたハブディレクトリ** です。AIアシスタントや検索スクリプトを「このフォルダ」を起点に走らせることで、本文執筆中に文脈に合う文献を素早く引き当てる運用を狙っています。

## ディレクトリ構成

```
PhD Thesis/                     ← このハブ(本ディレクトリ / GitHub 管理)
├── .gitignore
├── README.md                   ← この文書
├── CLAUDE.md                   ← AIアシスタント向けの参照ガイド(Cowork/Claude Code が読む)
├── scripts/
│   ├── outline.sh              ← tex 内の章・節構造をツリー抽出
│   ├── search-notes.sh         ← 本文・タグ・キーワード横断検索
│   ├── search-by-tag.sh        ← Obsidian タグ(#tag)で絞り込み
│   ├── list-citekeys.sh        ← vault 内の citekey 一覧
│   ├── git-log.sh              ← LaTeX リポジトリのコミット履歴表示
│   └── ai-context.sh           ← AIに渡す文脈バンドルを生成
└── templates/
    └── literature-note.md      ← 新規文献ノートの雛形
```

**運用方針**: スクリプトは Cowork 専用。`Thesis_PhD` と `Zotero` は Cowork プロジェクトに直接フォルダとして追加し、サンドボックスのマウントパス(`/sessions/*/mnt/`)経由でアクセスします。シンボリックリンクは不要です。

## マルチマシンセットアップ(新しいマシンでの初回手順)

```bash
# 1. このハブをクローン
git clone git@github.com:<username>/phd-thesis-hub.git "PhD Thesis"

# 2. LaTeX リポジトリをクローン(まだなければ)
git clone git@github.com:ikoanymg/Thesis_PhD.git ~/Latex_workspace/Thesis_PhD

# 3. Cowork でプロジェクトを開き、以下の3フォルダを追加:
#    - PhD Thesis/
#    - Thesis_PhD/  (~/Latex_workspace/Thesis_PhD)
#    - Zotero/      (~/Library/…/iCloud Vault/50_Resources/Zotero)
```

### 日常の同期フロー

```
Thesis_PhD/  →  git push/pull  (GitHub: ikoanymg/Thesis_PhD)
PhD Thesis/  →  git push/pull  (GitHub: <このハブ用リポジトリ>)
Zotero/      →  iCloud 自動同期
```

## 想定ワークフロー

1. **文献を集める**: Zotero に PDF・メタデータを登録。Citation key は Zotero 標準エクスポートのものをそのまま使う。
2. **要約ノートを書く**: Obsidian の `vault/` 配下に `{citekey}.md`(例: `Smith2020.md`)で要約ノートを作成。`templates/literature-note.md` を雛形に。
3. **bib を書き出す**: Zotero から `tex/d_thesis_ref.bib` に BibTeX を書き出す。citekey はエクスポート設定で安定化させること。
4. **執筆中に引用**: LaTeX 本文を書く際、関連文献を探したい段落について以下のいずれかで候補を引く。
   - `scripts/search-notes.sh "keyword1" "keyword2"` のようにキーワード検索
   - `scripts/search-by-tag.sh "tag-name"` のようにタグ検索
   - `scripts/ai-context.sh` を本文の段落に対して実行し、Claude などに渡すコンテキストを生成
5. **LaTeX に挿入**: 出力された citekey を `\cite{Smith2020}` で本文に貼る。

## スクリプトの基本的な使い方

```bash
# 章・節構造を抽出して全体の流れを掴む
./scripts/outline.sh                          # 全 .tex を走査
./scripts/outline.sh --depth section          # section までで止める
./scripts/outline.sh tex/Chapters/intro.tex   # 特定ファイルだけ

# キーワードで横断検索(本文・タグ・タイトル・著者などを横断)
./scripts/search-notes.sh "nonlinear fiber" "chi-3"

# Obsidian タグで絞り込み
./scripts/search-by-tag.sh optical-sampling

# 引用候補をまとめた AIプロンプト用文脈を出力(クリップボードへコピーするなど)
./scripts/ai-context.sh "Optical sampling using chi-3 nonlinearity..."
pbpaste | ./scripts/ai-context.sh
```

## AIアシスタントとの連携

このハブのルートを **Cowork / Claude Code のワークスペース** として開くと、AI は `tex/` の LaTeX ソースと `vault/` の要約ノートを同じ起点から参照できます。AI への指示・規約は `CLAUDE.md` に集約しているので、適宜更新してください。
