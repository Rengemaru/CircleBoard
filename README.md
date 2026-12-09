# CircleBoard

[![CI](https://github.com/Rengemaru/CircleBoard/actions/workflows/ci.yml/badge.svg?branch=develop)](https://github.com/Rengemaru/CircleBoard/actions/workflows/ci.yml)

大学サークルの**部室サイネージ兼企画掲示板**です。
部室前のディスプレイに「次に何があるか」を常時映し、部員は同じデータを
スマホやPCから見て参加を表明できます。

**公開URL: https://cb.fukupro.club** （ConoHa VPS / Docker Compose / Caddy）

| | |
|---|---|
| 開発形態 | 個人開発（企画・要件定義・設計・実装・インフラ・運用まで1人） |
| 期間 | 2026年8月〜（継続中） |
| 規模（2026年12月時点） | マージ済みPR 250本超 / RSpec 751 examples / マイグレーション 22本 |

## なぜ作ったか

サークルの連絡は Discord で流していましたが、**読んでいる部員は一部だけ**でした。
告知に反応するのはいつも同じ数人で、残りの人に直接聞くと「知らなかった」と返ってきます。

そこで、**全員が必ず前を通る部室にディスプレイを置き、そこに企画を映す**ことにしました。
調べに行かなくても目に入る場所に出せば、届く範囲が変わります。

もう1つの課題はプロジェクトの運営です。サークルは分野ごとの固定の「班」で
活動していましたが、人が減った班から止まっていきました。そこで活動の単位を、
目的ごとに集まって成果物を作る**プロジェクト**に移しています。
ところが、進め方のノウハウが無いと、部室に来ない人に渡したタスクが止まり、チームが崩れます。
CircleBoard のプロジェクト機能は、**初めて進行役をやる人を「次はこれを決める」と案内する**ためのものです。

## 何ができるか

| 機能 | 内容 |
|---|---|
| **サイネージ** | 部室ディスプレイ用の全画面ビュー。注目のイベントと動いているプロジェクトを、スマホで開けるQRコード付きで映す。60秒ごとに自動更新、端末ごとのトークンで認証 |
| **イベント** | LT会や新歓など単発の企画。**ログインしなくても見られる**。参加表明、定員、チラシ画像（1枚） |
| **注目スコア** | 「開催の近さ × 直近3日の勢い」でイベントの並びを毎日決める。管理者は1件だけ先頭にピン留めできる |
| **プロジェクト** | 継続して成果物を作る企画。**部員だけが見られる**。構想 → 募集 → 立ち上げ → 計画 → 実行 → 完了 の6フェーズで、次に進むのに足りないものを画面に出す |
| **進行役の引き継ぎ** | 副進行役を置き、進行役が就活などで抜けても付け替えて続けられる |
| **マイページ** | プロフィールの表示・編集、自分が作った企画・参加している企画の一覧 |
| **管理画面** | 利用状況、ユーザーの発行・停止・卒業、投稿の管理、ピン留め、サイネージ端末、タグ |

## 技術スタック

| レイヤー | 技術 |
|---|---|
| バックエンド | Ruby 3.4 / Rails 8.1（APIモード。JSONのみ返す） |
| フロントエンド | React 19 / TypeScript（strict）/ Vite / React Router / Tailwind CSS / smarthr-ui |
| DB | PostgreSQL 16 |
| テスト・Lint | RSpec + FactoryBot / Vitest / RuboCop（rails-omakase）/ ESLint + Prettier |
| インフラ | ConoHa VPS 2GB（Ubuntu 24.04）/ Docker Compose / Caddy（HTTPS自動更新） |
| CI/CD | GitHub Actions → ghcr.io → VPS に自動デプロイ |

**入れなかったものも決めています。** Next.js、GraphQL、Redis、Terraform などは、
部室サイネージとサークルの規模に対して過剰なので外しました。理由は
[`docs/design/spec-v2.2.md`](docs/design/spec-v2.2.md) §0 に判断の履歴として残しています。

```mermaid
flowchart LR
  subgraph 利用者
    PC[部員のスマホ・PC]
    SG[部室ディスプレイ<br>?token= で認証]
  end
  subgraph VPS[ConoHa VPS 2GB]
    CD[Caddy<br>HTTPS・静的配信]
    API[Rails API]
    DB[(PostgreSQL)]
    CR[cron<br>毎朝7時にスコア更新]
  end
  PC --> CD
  SG --> CD
  CD -->|/api| API --> DB
  CR --> API
  GH[GitHub Actions<br>ビルド・テスト] -->|イメージ| REG[ghcr.io] -->|main マージで自動デプロイ| VPS
```

## 設計で工夫したこと

| 論点 | 判断 | どこを見るか |
|---|---|---|
| **注目スコア** | 参加者数の**絶対値は使わない**。人気の企画がさらに有利になるだけで、参加を増やすというサイネージの目的に効かないため。係数は「締切感が主、勢いが従」になるよう決めた（近さ 0〜210点、勢い 0〜50点） | [`event.rb`](backend/app/models/event.rb)、[仕様書 §3](docs/design/spec-v2.2.md) |
| **スコアと表示条件で鮮度を分ける** | スコアは cron で1日1回だけ計算する（60秒ごとに叩かれるサイネージで毎回 COUNT を走らせない）。一方「載せる/外す」はリクエストのたびに判定し、終わったイベントが深夜まで残らないようにした | [仕様書 §3.5.1](docs/design/spec-v2.2.md) |
| **認可はAPIレスポンスで行う** | 未ログインのときは企画者名と参加者一覧を**JSONからキーごと落とす**。フロントで隠すと `curl` で見えてしまうため。一覧と詳細で同じシリアライザを使い、片方だけ漏れる事故を防ぐ | [`event_serializer.rb`](backend/app/serializers/event_serializer.rb) |
| **運用ルールをDB制約で守る** | ピン留めは全体で1件だけ。アプリの条件分岐ではなく**部分ユニークインデックス**で保証し、同時に押されても2件にならない | [`er.md`](docs/design/er.md)、[`schema.rb`](backend/db/schema.rb) |
| **サイネージのトークンは端末ごと** | 漏れたときに**その端末だけ止められる**。無効にしても行は消さず、いつどの端末を止めたかを追える | [`signages_controller.rb`](backend/app/controllers/api/signages_controller.rb) |
| **VPSでビルドしない** | 2GBのVPSで `docker build` するとメモリ不足で落ちる。ビルドは Actions に寄せ、コミットSHAのタグを切り戻し先にする。デプロイ前に `pg_dump` を取る | [`deploy.yml`](.github/workflows/deploy.yml)、[運用手順](docs/operations/runbook.md) |
| **カラムを今足すか後で足すか** | 「後から足すと既存の全行に値を入れ直す必要があるか」で決める。必要なら今（`role` など）、不要なら必要になってから（`suspended_at` など） | [仕様書 §0.3](docs/design/spec-v2.2.md) |

## 開発の進め方

- **仕様書を先に書き、仕様書を正とする。** テーブル定義・計算式・権限表は確定させてから実装し、
  実装中に矛盾が出たら直さずに止めて判断する（[`AGENTS.md`](AGENTS.md) §3-1）
- **PRは非テストコード300行まで。** レビューできる大きさに保つため、超えたら CI が落とす
  （[`pipeline-line-gate.yml`](.github/workflows/pipeline-line-gate.yml)）。テストは別枠で上限なし
- **CI**：PRごとに RSpec・RuboCop・ESLint・型チェック・Vitest を実行
- **ブランチ**：`feat/*` → `develop` に溜め、`develop` → `main` で本番に出す
- **AIとの分担**：実装には Claude Code を使い、守らせる規約を [`AGENTS.md`](AGENTS.md) に書いています。
  Issue にラベルを付けると「計画 → 実装 → 正確性・セキュリティの並列レビュー → 修正 → PR」まで進む
  パイプラインも組みました（[`docs/workflow/pipeline.md`](docs/workflow/pipeline.md)）。
  レビューや行数上限の仕組みはAIに変更させず、マージの判断は人間が行います
- **要件の決め方**：大きな機能は Claude・GPT・Gemini に案と反論を出させ、決定事項を自分で選んで
  文書に残しています（[`docs/features/`](docs/features/)）

## ドキュメント

| | |
|---|---|
| 仕様書（正） | [`docs/design/spec-v2.2.md`](docs/design/spec-v2.2.md) |
| API仕様 / ER図 | [`docs/design/api-spec.md`](docs/design/api-spec.md) / [`docs/design/er.md`](docs/design/er.md) |
| 機能別の仕様・決定事項 | [`docs/features/`](docs/features/) |
| 開発規約 | [`AGENTS.md`](AGENTS.md) |
| 運用手順（デプロイ・バックアップ・障害時） | [`docs/operations/runbook.md`](docs/operations/runbook.md) |
| 画面構造 | [`wireframes/`](wireframes/) |

---

# 開発者向け

## 構成

| ディレクトリ | 中身 | ポート |
|---|---|---|
| `backend/` | Rails 8.1 (APIモード) | 3000 |
| `frontend/` | React + Vite + TypeScript | 5173 |
| — | PostgreSQL 16 | （ホストに公開しない） |

## 必要なもの

- Docker Desktop（Compose v2 以上）

## セットアップ

```bash
git clone https://github.com/Rengemaru/CircleBoard.git
cd CircleBoard
cp .env.example .env
docker compose up -d
```

**これだけで動きます。** 初回は依存のインストールに数分かかります。
各コンテナの起動スクリプト（`backend/docker-entrypoint.dev.sh` / `frontend/docker-entrypoint.dev.sh`）が
次を自動で行うためです。

| | 内容 |
|---|---|
| backend | 足りない gem があれば `bundle install` → `db:prepare`（DB作成・マイグレーション・seed）→ Puma 起動 |
| frontend | `node_modules` が空なら `npm install` → Vite 起動 |

いずれも**足りないときだけ**実行するので、2回目以降の起動は待たされません。
進み具合は `docker compose logs -f backend` の `[dev]` 行で追えます。

`.env` は `.gitignore` 済みです。実値をコミットしないでください。

### 起動確認

```bash
docker compose ps
```

3サービスとも `Up` で `db` が `healthy`、`http://localhost:5173` にイベントが4件並べば成功です。

同じPCで別プロジェクトが 3000 / 5173 を使っていてポート衝突する場合は、
`.env` の `BACKEND_HOST_PORT` / `FRONTEND_HOST_PORT` を変更してください。
コンテナ内のポートは変わりません。
### Windows (PowerShell) の場合

`cp` の代わりに:

```powershell
Copy-Item .env.example .env
```

`docker compose` 以降のコマンドは macOS と同じです。

### ソースを直しても画面が変わらないとき

`frontend/vite.config.ts` で `server.watch.usePolling` を有効にしてあります。
Docker のバインドマウント越しではホスト側のファイル変更イベントがコンテナ内に
伝わらず、Vite が古いコードを配信し続けるためです。
それでも反映されない場合は `docker compose restart frontend` を実行してください。

## 画面

| URL | 内容 | 認証 |
|---|---|---|
| `/` | トップ。注目イベントとプロジェクト | ゲスト可 |
| `/events` `/events/:id` | イベント一覧・詳細 | ゲスト可（表示内容が変わる） |
| `/projects` `/projects/:id` | プロジェクト一覧・詳細 | **要ログイン** |
| `/create` | 企画作成 | 要ログイン |
| `/events/:id/edit` `/projects/:id/edit` | 企画の編集 | 要ログイン（イベントは作成者、プロジェクトは進行役・副進行役。管理者はどちらも） |
| `/me` `/me/edit` `/users/:id` | マイページ・プロフィール編集・他の部員のプロフィール | 要ログイン |
| `/login` `/legal` | ログイン・利用規約 | ゲスト可 |
| `/admin` `/admin/users` `/admin/users/new` `/admin/posts` `/admin/pin` `/admin/signage` `/admin/tags` | 管理画面 | **admin のみ** |
| `/password-change` | 初期パスワードのままの人を止める | 要ログイン |
| `/signage?token=…` | 部室ディスプレイ用の全画面ビュー | トークン |

イベントはゲストも見られるが、**企画者名と参加者一覧はログインしないと返ってこない**。
フロントで隠しているのではなく、APIのレスポンスからキーごと落としている。

## サイネージを部室のディスプレイに映す

1. `/admin/signage` で端末ごとにトークンを発行する
2. 表示された URL を、その端末の Chrome でキオスクモードで開く

```bash
chrome --kiosk "https://cb.fukupro.club/signage?token=<発行したトークン>"
```

端末ごとに分けるのは、**漏れたときにその端末の分だけ止められる**ようにするため。
無効にしても行は消さないので、どの端末をいつ止めたかが管理画面から追える。

60秒ごとに自動で再読み込みします。時計はそれとは独立に毎秒動きます
（止まっている画面か動いている画面かが、遠目に分かるようにするため）。

## 本番とデプロイ

**公開URL: https://cb.fukupro.club**

`main` にマージすると GitHub Actions が自動でデプロイします。手で打つ作業はありません。

```
feat/xxx ──PR──> develop ──PR(マージコミット)──> main ──自動──> 本番
                （溜める）                       （出す）
```

- **PR の base は `develop`**（既定ブランチ）。`main` はデプロイ用
- **`develop` → `main` は squash にしない。** 履歴が切り離され、次のマージで衝突する
- ビルドは Actions 側で行う。**VPS(2GB)で `docker build` するとメモリ不足で落ちる**
- イメージは `:latest` と `:<コミットSHA>` の2つのタグで ghcr.io に置く。**SHA タグが切り戻し先**
- デプロイの中で `pg_dump` を1回取ってから進む

| | どこを見るか |
|---|---|
| デプロイの中身 | [`.github/workflows/deploy.yml`](.github/workflows/deploy.yml) |
| 本番の構成 | [`docker-compose.prod.yml`](docker-compose.prod.yml) |
| **運用手順（初回デプロイ・バックアップ・復元・障害時）** | [`docs/operations/runbook.md`](docs/operations/runbook.md) |

HTTPS は Caddy が Let's Encrypt から自動取得・自動更新します。設定は `.env.production` の
`SITE_ADDRESS` にドメイン名を書く1行だけです。

## テスト・Lint

```bash
# Rails
docker compose exec backend bundle exec rspec      # テスト
docker compose exec backend bundle exec rubocop    # 静的解析
docker compose exec backend bundle exec rubocop -a # 自動修正

# React
docker compose exec frontend npm run lint
docker compose exec frontend npm run typecheck
docker compose exec frontend npm run format        # Prettier
```

テストカバレッジは `rspec` 実行時に SimpleCov が計測し、`backend/coverage/index.html` に出ます。
**現時点では計測するだけで、閾値でCIを落とす設定にはしていません。**

テストは網羅的には書きません。優先順位は `AGENTS.md` §6 のとおりで、
`Event#calculate_spotlight_score`（Phase 3 / T3-1）を最も厚く書きます。

## 注目スコアの日次更新

イベントの `spotlight_score` は cron で毎日7時に更新します（`backend/config/schedule.rb`）。

```bash
# 生成される crontab を確認する（書き込みはしない）
docker compose exec backend bundle exec whenever

# 手で1回実行する（cron を待たずに結果を見たいとき）
docker compose exec backend bin/rails runner 'Event.recalculate_spotlight_scores'
```

**開発環境でも本番でも、このファイルから cron は動きません。** コンテナに cron を
常駐させていないためです。**本番で動いているのは VPS のホスト側 crontab**で、
`ops/crontab.example` から `ops/spotlight.sh` を叩いています。
時刻を変えるときは両方を直してください。

スコアの計算式は `docs/design/spec-v2.2.md` §3 にあります。
「開催の近さ × 直近3日の勢い」で、参加者数の絶対値は使いません。

## よく使うコマンド

```bash
docker compose up -d          # 起動
docker compose down           # 停止
docker compose ps             # 状態確認
docker compose logs -f backend
docker compose exec db psql -U circleboard -d circleboard_development  # DBに入る
```

## 開発用データ

```bash
docker compose exec backend bin/rails db:seed
```

何度実行してもデータは増えません（`find_or_create_by` を使っています）。

### 開発用アカウント

パスワードは全員 `password123`（**開発環境専用**。本番では使わないこと）。
画面からパスワード・権限を変えたり停止したりしても、`db:seed` をもう一度流せば
この表の状態に戻ります。

| メールアドレス | 名前 | role |
|---|---|---|
| `admin@example.ac.jp` | 部長 管理 | admin |
| `taro@example.ac.jp` | 山田太郎 | member |
| `hanako@example.ac.jp` | 佐藤花子 | member |
| `ichiro@example.ac.jp` | 鈴木一郎 | member |

### 投入されるデータ

タグ9件 / イベント4件 / プロジェクト3件（募集中2・進行中1）/ イベント参加7件（うちキャンセル済み2）/ サイネージトークン1件。

イベント4件のうち1件は終了済み（`status: completed`）です。`GET /api/events` は
既定で募集中のみを返すため、**画面に並ぶのは3件**になります（`?status=completed` で終了分を確認できます）。

イベントの開催日は **3日後 / 8日後 / 20日後 / 10日前** に散らしてあります。注目スコア（`docs/design/spec-v2.2.md` §3）は「開催の近さ」で大きく変わるため、動作確認にはこのばらつきが要ります。
