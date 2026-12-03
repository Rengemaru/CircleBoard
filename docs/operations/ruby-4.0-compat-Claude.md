# Ruby 4.0 への対応の調査

- **作成日**：2026-12-03
- **作成**：Claude（Issue #335。Epic #330）
- **位置づけ**：調査だけ。**この時点では Ruby を上げない。** 実際に上げるのは #342（Rails 8.1 への移行が終わってから）
- **調べた対象**：develop `beebe74` の `backend/`

---

## 1. 結論

- **アプリのコードで直す場所はない。** Ruby 4.0 で消えた・移った標準ライブラリを、アプリのコードは直接使っていない
- **gem も、今の版のまま Ruby 4.0 で動く見込み。** ネイティブ拡張を持つ gem（pg・nokogiri）は Ruby 4.0 向けのビルド済みのものが出ている
- **Rails は 8.1 にしてから上げる。** Issue #335 の調べでは、Ruby 4.0 への対応は Rails 8.1.2 以降に入っている。Rails 7.2 / 8.0 のまま Ruby 4.0 にはしない
- **まだ確かめていないこと**：Ruby 4.0 の上で実際に `bundle install` と `bundle exec rspec` を走らせること（§4）

## 2. 標準ライブラリの変更とアプリの使い方

`app/`・`config/`・`lib/`・`spec/`・`db/`・`bin/`・`Gemfile` を grep した。

| Ruby 4.0 の変更 | アプリでの使い方 | 対応 |
|---|---|---|
| `cgi` は `cgi/escape` だけが残る | 使っていない | 不要 |
| `SortedSet` の削除 | 使っていない | 不要 |
| `ostruct`（`OpenStruct`）が bundled gem になる | 使っていない。`Gemfile.lock` にもない | 不要。使うときは Gemfile に足す |
| `benchmark` が bundled gem になる | アプリでは使っていない。`Gemfile.lock` に `benchmark (0.5.0)` がある（Rails の依存） | 不要 |
| `logger` が bundled gem になる | `config/application.rb:84` と `config/environments/production.rb:54` で `ActiveSupport::Logger.new` を使う。`Gemfile.lock` に `logger (1.7.0)` がある（activesupport の依存） | 不要 |

`base64`・`bigdecimal`・`drb`・`cgi` も、Rails の依存として `Gemfile.lock` に gem で入っている。標準ライブラリから外れても bundler が読み込むので影響しない。

## 3. gem の対応状況

rubygems.org の API で、各 gem の「動く Ruby の範囲」（`required_ruby_version`）を見た。

### ネイティブ拡張を持つ gem

| gem | 今の版 | 対応する Ruby | 判定 |
|---|---|---|---|
| pg | 1.6.3（ビルド済み x86_64-linux / aarch64-linux） | `>= 3.0, < 4.1.dev` | 4.0 で動く |
| nokogiri | 1.19.4（ビルド済み x86_64-linux-gnu / aarch64-linux-gnu） | `>= 3.2, < 4.1.dev` | 4.0 で動く |
| bcrypt | 3.1.22 | `>= 0` | 範囲は問題ない。ソースからビルドするので、実際に入るかは §4 で確かめる |
| bootsnap / msgpack / puma / nio4r / date / json / racc / debug / io-console / websocket-driver | Gemfile.lock の版 | どれも下限だけで、上限なし | 範囲は問題ない。ソースからビルドするものは §4 で確かめる |

### テストの道具

| gem | 今の版 | 対応する Ruby | 判定 |
|---|---|---|---|
| rspec-rails | 7.1.1 | `>= 2.7.0` | 範囲は問題ない。Phase 2（#337）で 8.x に上げる予定（8.1.0 は `>= 3.0.0`） |

## 4. 残っている確認

Issue #335 が求めている「Ruby 4.0 の上でテストを走らせて、落ちるところを洗い出す」はまだやっていない。2026-12-03 に、使い捨てのコンテナ（`ruby:4.0.10-slim`）で `bundle install` と `bundle exec rspec` を走らせようとしたが、許可の確認に答えがなく実行されなかった。

#342 に入る前に、次のどちらかで確かめる。

- 手元で：`backend/` を別の場所にコピーし、`ruby:4.0.x-slim` のコンテナで `bundle install` → `bundle exec rspec`（db は docker compose のネットワークにつなぐ）
- CI で：使い捨てのブランチで `backend/.ruby-version` を 4.0 に変え、PR を出して CI を回す（**マージしない**）

## 5. #342 でやること（後輩向け）

1. Rails 8.1 への移行（#339・#340）が終わっていることを確かめる
2. §4 の確認をする。落ちたテストがあれば、ここに追記する
3. `.ruby-version`（ルートと `backend/`）、`backend/Dockerfile`（`builder` と `runtime` の2か所）、`backend/Dockerfile.dev` を 4.0 にする。場所の一覧は `rails-upgrade-plan-Claude.md` §4
4. Ruby 4.0 で新しく bundled gem になったものを使い始めるときは、Gemfile に足す
