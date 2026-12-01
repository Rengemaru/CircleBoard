# 実装状況調査レポート — CircleBoard

- **調査日**: 2026-10-22
- **対象コミット**: `c514c5f`（最終コミット 2026-09-13 10:57、ブランチ `develop`）
- **方法**: 読み取り専用（コードの静的確認のみ。テスト実行・状態変更コマンドは未実施）
- **目的**: 設計文書と実際のコードのズレを洗い出す

> 本レポートは調査時点のコードを根拠付きで記録したもの。各行の `file:line` は当時の位置。
> 以後コードが変わった場合は行番号がずれる可能性がある。

---

## 1. サマリー

- **全体進捗: Phase 1〜4 はほぼ完了。** 基盤・認証・イベント/プロジェクトCRUD・参加系・サイネージ・ピン留め・トップページ・管理画面・テストまで一通り実装済み。設計メモで「未実装」とされていた項目（スマホ下部固定バー・プロフィール・Vitest）も既に入っている。
- **最大のズレは注目スコアの計算式。** 比較候補 A・B のどちらとも一致せず、両者を混ぜた**第3の式**（`max(0, 14 - 日数) × 15 + 直近3日の参加増加 × 10`）が実装・テスト済みで確定運用されている。
- **致命的なセキュリティ欠陥は未検出。** 認可はAPI側で実施、プロフィールもログイン必須。気になる点は軽微（サイネージトークンのDB等値比較、`requires_approval`/`allow_multiple` 列が未使用など）。

---

## 2. 前提情報

| 項目 | 内容 | 根拠 |
|---|---|---|
| 構成 | `backend/`（Rails API）, `frontend/`（React+Vite）, `docs/`, `wireframes/`, `ops/` | ルート `ls` |
| Rails | 7.2.3.2 | `backend/Gemfile.lock` |
| React | 19.2.8 | `frontend/package.json` |
| Vite | 8.2.0 | `frontend/package.json` |
| TypeScript | 6.0.2 | `frontend/package.json` |
| Tailwind | 3.4.19 | `frontend/package.json` |
| whenever gem | 導入あり | `backend/Gemfile.lock` |
| 最終コミット | 2026-09-13 10:57 | `git log -1` |
| ブランチ | `develop`（既定）, `main`, feature/fix 多数 | `git branch -a` |
| ドキュメント | README.md / ER図 `docs/er.md` / API仕様書 `docs/api-spec.md` / 仕様書 `docs/spec-v2.2.md` ほか | `ls docs` |

直近の作業傾向: サイネージ表示の作り込み（#327 ほか）、トップページのカードを枠ごとリンク化（#323-325）、企画詳細の操作を画面下端の固定バーに集約（#302/#313/#314/#320）、プロフィール編集のタブ化（#315）、全PRで rspec/rubocop/lint/typecheck を走らせるCI追加（#316）、Vitest 導入（#318/#319）。

---

## 3. フェーズ別進捗

### Phase 1 基盤 — ✅ 完了

| タスク | 判定 | 根拠 |
|---|---|---|
| Docker Compose | 完了 | `docker-compose.yml`, `docker-compose.prod.yml` |
| Rails APIモード | 完了 | `application_controller.rb:1`（`ActionController::API`） |
| Vite + Tailwind | 完了 | `vite.config.ts`, `tailwind.config.js`, `postcss.config.js` |
| CORS | 完了 | `backend/config/initializers/cors.rb`（オリジン環境変数化・credentials対応） |
| セッション認証基盤 | 完了 | `application_controller.rb:17-44`, `api/sessions_controller.rb` |

### Phase 2 — ✅ 完了

| タスク | 判定 | 根拠 |
|---|---|---|
| ログイン | 完了 | `resource :session`（`routes.rb`）, `sessions_controller.rb` |
| 管理者によるアカウント発行 | 完了 | `admin/users_controller.rb`, `AdminUserCreatePage.tsx` |
| イベントCRUD | 完了 | `events_controller.rb` |
| プロジェクトCRUD | 完了 | `projects_controller.rb:1-134` |
| タグ（seeds.rb） | 完了 | `db/seeds.rb:42`（9タグ定義） |
| イベント参加表明・キャンセル | 完了 | `event_participations_controller.rb` |
| プロジェクト参加申請 | 完了（**即時承認**） | `project_participations_controller.rb:22`（status: approved 固定） |

### Phase 3 サイネージ — ✅ 完了

| タスク | 判定 | 根拠 |
|---|---|---|
| 注目スコア計算 | 完了 | `event.rb:92-103` |
| whenever（毎日7時cron） | 完了（本番は別経路） | `config/schedule.rb:22`。本番は `ops/crontab.example`→`ops/spotlight.sh`（`schedule.rb:5-9` に明記） |
| サイネージトークン認証 | 完了 | `signages_controller.rb:28-33` |
| サイネージページ | 完了 | `frontend/src/pages/SignagePage.tsx` |
| 60秒自動リロード | 完了 | `SignagePage.tsx:22,146` |
| 管理者ピン留め | 完了 | `admin/pins_controller.rb`, `AdminPinsPage.tsx` |
| トークン管理UI | 完了 | `admin/signage_tokens_controller.rb`, `AdminSignageTokensPage.tsx` |

### Phase 4 — ✅ 完了

| タスク | 判定 | 根拠 |
|---|---|---|
| トップページ（注目4枠＋一覧プレビュー） | 完了 | `TopPage.tsx:27,123,276` |
| レスポンシブ対応 | 完了 | `TopPage.tsx:136`（`sm:grid-cols-2`）等 |
| エラーハンドリング | 完了 | `render_error`（`application_controller.rb:115`）, `ui/ErrorNote.tsx` |
| テスト | 完了（backend 手厚い / frontend 最小） | `backend/spec/` に request/model spec 多数、frontend は Vitest（`markdown.test.ts` 等） |

---

## 4. DBスキーマ照合

出典: `backend/db/schema.rb`（version `2026_09_12_141358`）

### users（`schema.rb:131-146`）

| 設計で期待 | コード | 判定 |
|---|---|---|
| name, email, password_digest, enrollment_year, graduation_year, suspended_at | 全てあり | 一致 |
| is_active_override | **無し**。`graduation_year` からの計算で現役/卒業を判定 | 不足/設計変更 |
| profile_image, profile_text | **無し** | 不足（意図的に不採用） |
| （余分）role, department, bio, pronouns, password_changed_at | あり | 余分（プロフィール機能・初期PW強制変更で追加） |

### events（`schema.rb:38-56`）

| 期待 | コード | 判定 |
|---|---|---|
| visibility(active/trashed) | `event.rb:3` | 一致 |
| status(recruiting/completed) | `event.rb:2` | 一致 |
| recurrence_type | あり（`event.rb:5`、🟡DBだけ） | 一致 |
| 人数制限 | `capacity` | 一致 |
| spotlight_score, pinned, owner_id, external_url | あり | 一致 |

### projects（`schema.rb:81-95`）

| 期待 | コード | 判定 |
|---|---|---|
| status(recruiting/in_progress/completed) | `project.rb:2` | 一致 |
| visibility | あり | 一致 |
| recurrence_type | あり（🟡DBだけ） | 一致 |
| allow_multiple | 列あり（`schema.rb:88`、default true） | 一致（**アプリ未使用**） |
| requires_approval | 列あり（`schema.rb:87`、default false） | 一致（**アプリ未使用**） |

### organizers（ポリモーフィック）

| 期待 | コード | 判定 |
|---|---|---|
| organizers テーブル | **存在しない**。`events.owner_id` / `projects.owner_id` の直接カラムで運用 | 設計と不一致（意図的） |

CLAUDE.md §10・`routes.rb` に「co_organizer は MVP対象外、owner_id のみで運用」と明記。

### participations

| 期待 | コード | 判定 |
|---|---|---|
| event_participations（cancelled_at） | `schema.rb:17-26`、`(cancelled_at IS NULL)` の部分ユニーク索引で二重参加防止 | 一致 |
| project_participations（status, approved_at） | `schema.rb:58-71`。＋ `withdrawal_requested_at`, `cancelled_at`（脱退機能で追加） | 一致＋余分 |

### tags / 中間テーブル

| 期待 | コード | 判定 |
|---|---|---|
| tags（category） | `schema.rb:105-110`、UNIQUE(name, category) | 一致 |
| event_tags / project_tags | あり | 一致 |
| （余分）user_tags, user_links | あり（プロフィール機能） | 余分 |

### signage_tokens（`schema.rb:97-103`）

| 期待 | コード | 判定 |
|---|---|---|
| token, name, revoked_at | あり | 一致 |
| last_accessed_at | **無し** | 不足 |
| display_type | **無し** | 不足 |

### ピン留め枠の保存方法

- 専用テーブルは無し。`events.pinned`（boolean）＋ 部分ユニークインデックス `index_events_single_pinned (pinned=true で unique)`（`schema.rb:51`）で「全体で常に1件」をDB制約として保証。
- 切替は `admin/pins_controller.rb:19-22` で「旧ピンを外す→新ピンを立てる」を同一トランザクションで実施。

---

## 5. 設計文書で食い違う5点

### 5-1. スマホ専用UI

| 項目 | 結果 |
|---|---|
| ボトムナビ | 無し（CLAUDE.md §10で不採用明記） |
| FAB（右下浮遊ボタン） | 無し |
| スティッキー/固定アクションバー | **あり** = `components/DetailActionBar.tsx`。全幅で常時 `position: fixed`（`:59`）。PC 1024px以上で高さ100px、未満で72px |
| 使用箇所 | `EventDetailPage.tsx`, `ProjectDetailPage.tsx` |

ナビゲーションではなく「その画面の主操作を画面下端に固定」するもの。CLAUDE.md §10 の例外規定（Issue #302）どおり。smarthr-ui の `FloatArea` は最終的に外して素のdivに（`DetailActionBar.tsx:17-20`）。

### 5-2. 管理者画面

`/admin` 配下は 7 ルート（`App.tsx:56-62`）: `/admin`（ダッシュボード）, `/admin/users`, `/admin/users/new`, `/admin/posts`, `/admin/pin`, `/admin/signage`, `/admin/tags`。

ユーザー一覧（`AdminUsersPage.tsx`）:
- 検索あり（名前・メール、`:161`）。ただし**クライアント側フィルタ**（`:146`）で、APIには検索paramを送っていない。
- 停止/解除あり（`:212`、`admin/suspensions_controller`）
- 削除あり（`:279`、確認ダイアログ付き）
- 編集あり（権限と学年のみ。氏名・メールは本人が `/me/edit`。`:42-43`）

### 5-3. 注目スコアの式 ★最重要

コード引用（`event.rb:92-103`）:

```ruby
def calculate_spotlight_score
  days_until = (starts_at.to_date - Date.current).to_i
  imminence = [ 0, SPOTLIGHT_IMMINENCE_WINDOW - days_until ].max
  momentum = event_participations
               .where(cancelled_at: nil)
               .where(created_at: SPOTLIGHT_MOMENTUM_WINDOW.days.ago..)
               .count
  imminence * SPOTLIGHT_IMMINENCE_WEIGHT + momentum * SPOTLIGHT_MOMENTUM_WEIGHT
end
```

定数（`event.rb:26-29`）: `IMMINENCE_WEIGHT=15`, `MOMENTUM_WEIGHT=10`, `IMMINENCE_WINDOW=14`, `MOMENTUM_WINDOW=3`。

実装式:

```
spotlight_score = max(0, 14 - 開催までの日数) × 15 + 直近3日間の参加増加数 × 10
```

| 候補 | 開催間近の重み | 勢いの窓 | 勢いの重み | 実装と一致？ |
|---|---|---|---|---|
| A | ×15 | 48時間 | ×10 | ❌（窓が3日） |
| B | ×1 | 3日 | ×3 | ❌（重みが違う） |
| 実装 | ×15 | 3日 | ×10 | — |

→ A と B のどちらでもない折衷版。Aの重み（15/10）とBの窓（3日）を組み合わせたもの。コメント（`event.rb:24,96`）とテスト（`event_spotlight_score_spec.rb:5`）にも同じ式が明記され、確定運用になっている。

付随チェック:
- 「開催当日23時以降は除外」→ **実装あり**。`event.rb:63-67`（`upcoming_from`）＋ `spotlight_targets`（`event.rb:69`）。境界テストも `event_spotlight_score_spec.rb:164-193`（22:59含む / 23:00外す）。
- 「4枠のうち1枠は管理者ピン留め」→ **実装あり**。`signages_controller.rb:40-45`（`order(pinned: :desc, spotlight_score: :desc, ...).limit(4)`）。ただし「1枠固定で残り3枠」ではなく「ピンを先頭に、合計4件」という作り（ピンが無ければ4件ともスコア順）。

> ⚠️ この式は `docs/spec-v2.2.md §3`（確定済みと明記された部分）に関わる。仕様書がA/Bのどちらかを「確定」と書いているなら、コードと食い違っており CLAUDE.md §3-1 の「必ず止まる」対象。仕様書§3の現物との突き合わせが必要（§7 参照）。

### 5-4. プロフィール

| 項目 | 結果 |
|---|---|
| profile関連カラム | `users.department`, `users.bio`, `users.pronouns`（`schema.rb:142-144`）＋ `user_links`, `user_tags` |
| profile_image / profile_text | 無し（画像は不採用） |
| Active Storage | 未導入。`application.rb:8` で `# require "active_storage/engine" # 使わない` |
| プロフィール画面 | あり。`MyPage.tsx`, `MyProfileEditPage.tsx`, `UserProfilePage.tsx`、API `users_controller.rb` |

CLAUDE.md §10「画像アップロードは不採用、表示・編集は2026-09-10実装済み」と整合。

### 5-5. ヘルスチェック

- `/healthz` あり（`routes.rb:3`, `healthz_controller.rb`）。`/api` 配下ではなく認証不要、DBには触れず `{status:"ok"}` のみ返す。
- Rails標準の `/up` は未使用。

---

## 6. 気になった点（重要度つき）

| 重要度 | 内容 | 根拠 |
|---|---|---|
| 🟠 中 | 注目スコア式が仕様書§3と一致しているか要確認。コードは第3案。仕様書がA/Bを「確定」と書いているなら CLAUDE.md §3-1 の「止まる」対象の不整合 | `event.rb:92`, 仕様書§3（未確認） |
| 🟡 低 | `requires_approval` / `allow_multiple` が完全に未使用。列はあるがアプリに参照ゼロ。参加は常に即時承認。「🟡DBだけ」の意図的状態だが、説明できる状態にしておくと良い | grep結果（app配下に出現なし）, `project_participations_controller.rb:22` |
| 🟡 低 | サイネージトークンの比較がDB等値検索（`signages_controller.rb:29`）。`SecureRandom.hex(16)`=128bitで総当たりは非現実的なので実害は小さいが、定数時間比較ではない点は認識しておくと良い。存在/非存在を漏らさないため 401でなく 404 を返す配慮はされている | `signages_controller.rb:29-33`, `signage_token.rb:25` |
| 🟢 情報 | 管理ユーザー検索はクライアント側フィルタ。APIは全件返す（`AdminUsersPage.tsx:146`）。部員規模なら問題ないが、件数が増えると全件取得になる | `AdminUsersPage.tsx:146` |
| 🟢 良い点 | 未ログインでプロジェクトAPIに触れない（`projects_controller.rb:9`, `users_controller.rb:5`）。イベントは未ログイン可だが `EventSerializer` が owner/participants をキーごと落とす（`event_serializer.rb:46`）。サイネージは `current_user: nil` 固定で owner が構造的に漏れない | 各該当行 |
| 🟢 良い点 | 停止中ユーザーは発行済みセッションでも即・未ログイン扱い（`application_controller.rb:26`） | 同左 |
| 🟢 情報 | whenever の本番非使用に注意喚起がコード内にある。本番cronは `ops/crontab.example`→`ops/spotlight.sh`。時刻変更は両方直す必要 | `schedule.rb:5-9` |

---

## 7. コードから確認できなかったこと（未確認）

1. `docs/spec-v2.2.md §3` の注目スコア式の現物。コードは第3案だが、仕様書がA/B/第3案のどれを「確定」と書いているかは仕様書本文の照合が必要。**最大の要確認点。**
2. 実際にテストが通るか（`rspec` / `vitest` の実行結果）。状態変更を避けたため未実行。テストの存在と内容は確認したが、グリーンかどうかは未確認。
3. マイグレーションと `schema.rb` の完全一致。主要テーブルは schema で確認済みだが、`db/migrate/` 全17ファイルの一行ずつの照合は未実施。
4. `is_active_override` の扱いが「意図的廃止」か「実装漏れ」か。コードに列が無いことは確認したが、仕様書側で今も必須とされているかは未確認。
5. 本番cron（`ops/crontab.example` / `ops/spotlight.sh`）の中身。`schedule.rb` のコメントから存在は分かるが、ファイルの中身は未確認。
6. サイネージの60秒リロードやトップ4枠が実画面で正しく動くか（ブラウザ実行）。コード上の確認のみ。
