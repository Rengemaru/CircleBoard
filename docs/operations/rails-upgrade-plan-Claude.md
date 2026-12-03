# Rails / Ruby 移行計画

- **作成日**：2026-12-03
- **作成**：Claude（Issue #331。Epic #330）
- **目的**：移行で触る場所と gem の現在地を1枚にまとめ、Phase 1 以降の前提を固定する

---

## 1. 現在地と目標

| | 今 | 目標 | 備考 |
|---|---|---|---|
| Ruby | 3.3.12 | **3.4.13** | Epic 作成時（2026-10-23）は 3.4.12 が最新だった。Docker Hub に `3.4.13-slim` が出ているので、最新のパッチに合わせる |
| Rails | 7.2.3.2 | **8.1.4.1** | Epic 作成時は 8.1.4。2026-11-04 にセキュリティ修正の 8.1.4.1 が出ている |
| 途中の Rails | | 7.2.4（2026-09-24）→ 8.0.5.2（2026-11-04） | 8.0 はセキュリティ修正の期間が 2026-11-07 に終わっている。**通過点としてだけ使い**、本番には 8.1 で出す |
| `load_defaults` | 7.2 | 8.1 | Phase 5（#340）で段階的に上げる |

## 2. `bundle outdated --only-explicit` の実測（2026-12-03）

```
Gem          Current   Latest    Requested             Groups
bootsnap     1.25.0    1.26.2    >= 0                  default
brakeman     8.0.6     8.1.1     >= 0                  development, test
pg           1.6.3     1.7.0     ~> 1.1                default
puma         8.0.2     8.1.4     >= 5.0                default
rails        7.2.3.2   8.1.4.1   ~> 7.2.3, >= 7.2.3.2  default
rspec-rails  7.1.1     8.1.0     ~> 7.1                development, test
simplecov    1.1.1     1.3.2     >= 0                  test
tzinfo-data  1.2026.3  1.2026.6  >= 0                  default
whenever     1.1.2     1.1.4     >= 0                  default
```

## 3. gem の対応表

Rails に依存する gem だけを見る。gemspec の依存は rubygems.org の API で確かめた。

| gem | 今 | Rails 8.0 / 8.1 で | いつ上げるか |
|---|---|---|---|
| rspec-rails | 7.1.1（`~> 7.1`） | 8.1.0 は `railties >= 7.2`。7.2 のうちに上げられる | **Phase 2（#337）で 8.x に上げる**。Rails を上げる PR と分けて、テストの道具が変わった影響だけを先に確かめる |
| factory_bot_rails | 6.5.1 | `railties >= 6.1.0`。そのまま使える | 上げなくてよい |
| rack-cors | 3.0.0 | Rails に依存しない（`rack >= 3.0.14`） | 上げなくてよい |
| rack-attack | 6.8.0 | Rails に依存しない（`rack < 4`） | 上げなくてよい |
| rubocop-rails-omakase | 1.1.0 | Rails に依存しない | 上げなくてよい。新しい規約で違反が出たら、その PR で直す |
| whenever | 1.1.2 | Rails に依存しない | 上げなくてよい |
| bootsnap / pg / puma / brakeman / simplecov / tzinfo-data | 上の表 | Rails 8.1 の `rails new` の初期値と矛盾しない | 各 Phase で `bundle update` に巻き込まれる分はそのまま受け入れる |

## 4. 移行で触る場所

| 場所 | 今の中身 | どの Phase で変えるか |
|---|---|---|
| `backend/.ruby-version` | `ruby-3.3.12`。CI の `ruby/setup-ruby` は `working-directory: backend` なのでこちらを読む。ルートに `.ruby-version` はない | Phase 1（#336） |
| `.github/workflows/ci.yml` | `ruby/setup-ruby@v1.321.0`。この版は Ruby 3.4.10 までしか入れられない | Phase 1。3.4.13 を知っている版（v1.342.0 以降）に上げる |
| `backend/Dockerfile.dev` | `FROM ruby:3.3-slim` | Phase 1 |
| `backend/Dockerfile`（本番） | `builder` と `runtime` の2か所が `FROM ruby:3.3-slim` | Phase 1。**2か所とも変える**（片方だけだと、ビルドした gem のネイティブ拡張が実行時の Ruby と合わない） |
| `backend/config/schedule.rb` | コメントに「実行イメージは ruby:3.3-slim」 | Phase 1 でコメントを直す |
| `backend/Gemfile` | `gem "rails", "~> 7.2.3", ">= 7.2.3.2"`、`gem "rspec-rails", "~> 7.1"` | Phase 2〜4 |
| `backend/config/application.rb` | `config.load_defaults 7.2`（24行目） | Phase 5 |
| `bin/rails app:update` の差分 | 未確認 | Phase 3・4。差分が大きいときは設定ファイルごとに PR を分ける（AGENTS.md §11-1） |
| whenever の本番の経路 | 本番は `schedule.rb` ではなく `ops/crontab.example` → VPS の crontab → `ops/spotlight.sh` が `docker compose exec` する | Ruby・Rails の版には依存しない。コンテナ名・コマンドが変わらないことだけ Phase 1 で確かめる |

### Active Storage を使っていないことの確認
- `backend/config/application.rb` 8行目で `require "active_storage/engine"` をコメントアウトしている
- `backend/db/migrate/` の17本に Active Storage のマイグレーション（`create_active_storage_tables`）は**ない**
- → `bin/rails app:update` が Active Storage 関係のファイルやマイグレーションを足そうとしても、取り込まない

## 5. 安全網の現在地

- `bundle exec rspec`：**657 件、失敗 0**（2026-12-03、develop `7e2f16e`）
- SimpleCov：**行カバレッジ 98.57%（983 行中 969 行）**。rspec の出力の最後に1行出るので、CI のログでも見える
- `bundle exec rubocop`：146 ファイル、違反 0
- 通っていない行（SimpleCov の数え方で14行、ファイルでは10か所）は次のとおり。#333 でここにテストを足すかを決める
  - 同時に2回押されたときの `RecordNotUnique` の救済：参加表明2本、タグの `find_or_create_by!`
  - プロジェクトが見つからないときの 404：脱退申請・脱退の審査
  - プロジェクトの更新が検証で失敗したときの 422
  - `User` の学年の計算で、どの課程にも当てはまらないときの戻り値と、スキルの件数の上限のエラー
  - サイネージ用のシリアライザで、タグを持つイベント・プロジェクトのタグの変換（テストのデータにタグがない）

## 6. 順番

Epic #330 の順番どおりに進める。

1. Phase 0：#331（この文書）→ #332（カバレッジの見える化）→ #333（足りないテスト）→ #334（バックアップの復元のリハーサル）→ #335（Ruby 4.0 の調査）
2. Phase 1：#336 Ruby 3.4.13
3. Phase 2：#337 Rails 7.2.4、rspec-rails 8.x、非推奨の警告を `:raise` にして全部直す
4. Phase 3：#338 Rails 8.0.5.2（`load_defaults` は 7.2 のまま）
5. Phase 4：#339 Rails 8.1.4.1
6. Phase 5：#340 `load_defaults` を 8.1 へ
7. Phase 6：#341 仕様書・手順書と「年1回の Rails 更新手順書」

### 本番に出す判断
- 本番（`main` への push で自動デプロイ）に出すのは**人間が決める**。Claude は develop へのマージまでを行う
- #334（バックアップの復元とロールバックのリハーサル）は VPS での作業なので人間が行う。Claude は手順書だけを用意する

## 7. AGENTS.md に要る変更（人間が対応）

AGENTS.md は §11-6 で Claude が変えない。移行が終わったら、オーナーが次を直す。

| 場所 | 今 | 直し方 |
|---|---|---|
| §1 技術スタック表 | 「Rails 7.x（APIモード）」 | 「Rails 8.x（APIモード）」 |

ほかに版を書いている箇所はない（§6 の注目スコアのテスト、§8 のコマンドは版に依存しない）。
