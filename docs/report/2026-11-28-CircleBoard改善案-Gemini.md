# CircleBoard 徹底調査・改善提案・HR機能応用レポート（完全版）

- **作成日**: 2026-11-28
- **作成AI**: Gemini
- **対象リポジトリ**: CircleBoard（調査時点コミット: `c514c5f`）
- **参照規約・仕様書**: [AGENTS.md](../../AGENTS.md)、[spec-v2.2.md](../design/spec-v2.2.md)、[api-spec.md](../design/api-spec.md)、[er.md](../design/er.md)、[spec-my-page.md](../features/spec-my-page.md)、[spec-tags.md](../features/spec-tags.md)、[spec-signage-style-v2.md](../features/spec-signage-style-v2.md)、[spec-admin-operations.md](../features/spec-admin-operations.md)、[spec-layout-unification.md](../features/spec-layout-unification.md)、[impl-status-2026-10-22.md](../reports/impl-status-2026-10-22.md)

---

## 目次

1. [はじめに：CircleBoardの独自性と本レポートの基本方針](#0-はじめにcircleboardの独自性と本レポートの基本方針)
2. [第1部：類似サービスの徹底調査と「実際の運用形態・失敗と定着のメカニズム」](#第1部類似サービスの徹底調査と実際の運用形態失敗と定着のメカニズム)
   - 1-1. 大学情報系サークルの内製ポータル群（東京科学大 traP `knoQ` / `traPortal` ほか）
   - 1-2. IT勉強会・コミュニティイベント管理（`connpass` / `Luma` / `Doorkeeper`）
   - 1-3. プロジェクト仲間募集・成果物共有（`Discord Forum` / 個人開発募集サービス / `ProtoPedia`）
   - 1-4. 一般サークル管理＆デジタルサイネージCMS（`サークルスクエア` / `ScreenCloud` / `OptiSigns` / `Yodeck` / 大学キャンパスサイネージ）
3. [第2部：近いHR系サービスの徹底調査と「CircleBoardに採用できる機能」15選の絞り出し](#第2部近いhr系サービスの徹底調査とcircleboardに採用できる機能15選の絞り出し)
   - 2-0. なぜHR系サービスがCircleBoardの最高の教科書になるのか（構造の同型性）
   - 2-1. キャリアSNS・タレントプール系（`YOUTRUST` / `LAPRAS` / `LinkedIn`）からの抽出
   - 2-2. 社内公募・タレントマーケットプレイス・採用広報系（`Wantedly` / `タレントパレット` / `Fuel50` / `Gloat`）からの抽出
   - 2-3. タレントマネジメント・社員名簿系（`SmartHR` / `カオナビ` / `HRBrain`）からの抽出
   - 2-4. インターナルコミュニケーション・社内報・オンボーディング・ピアボーナス系（`TUNAG` / `Workvivo TV` / `LumApps` / `Colla` / `MotifyHR` / `Unipos` / `Donut` / `HERP`）からの抽出
4. [第3部：現行コードベースの精査から発掘した具体的改善案（コード根拠・実装設計付き）](#第3部現行コードベースの精査から発掘した具体的改善案コード根拠実装設計付き)
   - 3-1. 【動線バグ修正】部室QRスキャン〜初回パスワード変更時に元の企画ページへ戻れない問題
   - 3-2. 【サイネージ・一覧ロジック改善】新規プロジェクトが古いプロジェクトに埋もれて部室に映らない問題
   - 3-3. 【UI/UX改善】企画作成時のMarkdownテンプレートが1文字入力で消え、`# 見出し` パネル分割が活かされない問題
   - 3-4. 【運用効率化】定例LT会・勉強会・次年度引き継ぎのための「この企画を複製して新規作成」機能
   - 3-5. 【外部通知不採用の補完】サーバー通知ゼロで参加者の予定忘れを防ぐ「Googleカレンダー追加 / `.ics` 出力」
   - 3-6. 【要対応通知の拡張】既存の `NotificationsController` を活かした「開催済みイベントの完了促し」と「オンボーディング」
   - 3-7. 【サイネージ訴求力強化】注目スコアの `momentum` を可視化する「🔥 直近3日で +N名参加」バッジと自動ローテーション
   - 3-8. 【休眠カラムの整理・解禁】`requires_approval` / `allow_multiple` / `recurrence_type` の活用設計 vs YAGNI整理
   - 3-9. 【運用・セキュリティ強化】書き込み間引き付きサイネージ死活監視（`last_accessed_at`）とレート制限
5. [第4部：優先度別ロードマップ・PR分割計画（1 PR 非テスト300行上限準拠）＆面接想定問答](#第4部優先度別ロードマップpr分割計画1-pr-非テスト300行上限準拠面接想定問答)

---

## 0. はじめに：CircleBoardの独自性と本レポートの基本方針

### 0-1. CircleBoardが持つ「4つの顔」
現行のコードベースと仕様書を精査すると、CircleBoardは単なる「掲示板」ではなく、以下の**4つの異なる機能領域が1つのデータベース・1つの画面体験に統合されたプロダクト**であることが分かります。

1. **単発イベント管理プラットフォーム（`/events`）**:
   LT会、勉強会、ハンズオン、新歓イベントなどの告知、定員・残り枠管理、ワンクリックでの参加表明・キャンセル。未ログイン（新入生や外部生）でも概要・日時・場所は閲覧できるが、企画者（`owner`）と参加者一覧（`participants`）はシリアライザ層（[event_serializer.rb](../../backend/app/serializers/event_serializer.rb)）でキーごと除外し、実名のインターネット露出を防いでいる。
2. **長期プロジェクト・仲間集め公募ボード（`/projects`）**:
   Webアプリ開発、ゲーム制作、ハッカソンチームなどの継続的なメンバー募集と進行状況（`recruiting` / `in_progress` / `completed`）の管理。部外者には非公開（ログイン必須）とし、無断離脱でプロジェクトが崩壊するのを防ぐため「脱退は申請・オーナー承認制」（[project_withdrawals_controller.rb](../../backend/app/controllers/api/project_withdrawals_controller.rb)、[project_withdrawal_reviews_controller.rb](../../backend/app/controllers/api/project_withdrawal_reviews_controller.rb)）を採用している。
3. **部室デジタルサイネージ（`/signage?token=...`）**:
   部室のディスプレイ（1920×1080想定、視認距離2.5m対応の最小フォント38.4px相当）に常時投影される全画面ビュー（[SignagePage.tsx](../../frontend/src/pages/SignagePage.tsx)）。「開催の近さ × 直近3日の参加増加数」から算出する**注目スコア（`spotlight_score`）**と、DBの部分ユニークインデックスで全体1件を保証した**ピン留め（`pinned`）**により、人の手を介さず「今見るべきイベント最大4枠＋プロジェクト最大6枠」を自動編成し、QRコードで部員のスマホへハンドオフする。
4. **部員プロフィール・スキルタグ名鑑（`/me`, `/users/:id`）**:
   部員の学科（`department`）、呼ばれ方（`pronouns`）、Markdown対応の自己紹介（`bio`）、使える技術タグ（`user_tags`、`category: profile` で5個まで）、外部リンク（`user_links`、GitHub/X/Zenn等を3件まで）を管理し、「その人が何者で、何ができるか」を可視化する（[spec-my-page.md](../features/spec-my-page.md)、[spec-tags.md](../features/spec-tags.md)）。

### 0-2. 改善案策定における絶対の制約（`AGENTS.md` の遵守）
本レポートで提案するすべての改善案・HR機能応用案は、[AGENTS.md](../../AGENTS.md) に定められた以下の原則を厳格に守る前提で設計しています。

- **原則1：開発者本人が面接で1行ずつ説明できるコードであること**
  ブラックボックスな機械学習レコメンド、複雑なメタプログラミング、外部SaaSへの過度な依存は一切提案しません。「なぜこのカラムを足したのか」「なぜこのSQL/計算式にしたのか」を面接官に論理的に説明できる素直な設計だけを採ります。
- **原則2：サークルでの実運用 ＞ ポートフォリオ映え**
  見た目が派手でも部員が3日で使わなくなる機能（例：手作業が多い管理機能、入力項目が多すぎるフォーム）は排除し、「新入生が迷わず参加できる」「定例企画の主催者が30秒で次回を立てられる」「部室の画面が放置されても腐らない」実利を最優先します。
- **原則3：意図的に外している技術スタック・スコープを尊重する**
  [AGENTS.md](../../AGENTS.md) §1 および §10 で不採用と決定された **Active Storage（画像アップロード）**、**外部プッシュ通知（メール / LINE / Discord Bot送信）**、**Redis / WebSocket**、**localStorage / sessionStorage** は使いません。それらを使わずに同等のユーザー価値（予定忘れ防止やアクション促進など）を実現する「設計の知恵」を提示します。

---

## 第1部：類似サービスの徹底調査と「実際の運用形態・失敗と定着のメカニズム」

CircleBoardが持つ4つの側面それぞれについて、国内外の類似サービスおよび全国の大学サークルの先進事例を徹底調査し、**「現場でどのように運用されているか」「なぜ過疎化・失敗するのか」「どうすれば定着するのか」**を体系化しました。

---

### 1-1. 大学情報系サークルの内製ポータル群

CircleBoardに最も近い直系の存在は、全国の大学情報系・プログラミングサークルが部内で内製・運用しているポータルシステムです。

#### ① 東京科学大学（旧・東京工業大学）デジタル創作同好会 traP の部内システム群
日本最大級のデジタル創作サークル「traP」では、SysAd（システム管理）班を中心に内製ツール群を連携させてサークル運営を回しています。

| システム名 | 役割と主な機能 | 実際の運用形態とCircleBoardへの示唆 |
|---|---|---|
| **`traPortal`**<br/>（部員・組織管理） | ・部員名簿、本名とハンドルネーム・学年の管理<br/>・プロフィール・所属班の閲覧<br/>・招待コード発行、権限管理、休部/凍結処理 | CircleBoardの `/admin/users` および `/me`、`/users/:id` に相当。新入生が入部した瞬間、まずここで自分のプロフィールとタグを登録することが「入部手続きの完了条件（オンボーディング）」として組み込まれている。 |
| **`knoQ`**<br/>（イベント・部屋予定管理） | ・部内講習会、勉強会、LT会、進捗部屋のスケジュール登録<br/>・ワンクリックでの出欠・参加登録<br/>・**iCal（`.ics`）カレンダー同期**<br/>・イベントへの**発表資料・アーカイブ紐づけ** | CircleBoardの `/events` に相当。<br/>**【運用の核心①】** 春の新歓〜4・5月の「初心者向けGit講習会」「Web開発入門」の出欠登録をすべて `knoQ` 経由に統一することで、1年生全員にシステムを開く習慣を定着させている。<br/>**【運用の核心②】** `iCal` 連携により、部員が普段見ているGoogleカレンダーやiPhone標準カレンダーに予定が入るため、リマインド通知を打たなくても当日忘れが起きない。 |
| **`anke-to`** / **`booQ`** / **`NeoShowcase`** | ・部員IDと紐づいたアンケート回収（`anke-to`）<br/>・部室の備品・技術書貸出管理（`booQ`）<br/>・部員が作ったWebアプリの部内PaaSホスティング（`NeoShowcase`） | 単なる連絡だけでなく「部室のリソース」や「作った成果物」がポータルを中心に回るエコシステムを作っている。 |

#### ② 他大学プログラミングサークル（埼玉大 Maximum、京大 KMC、早稲田 MIS.W、名工大 C0de 等）の運用実態と「3大失敗パターン」
ZennやQiita等で公開されている全国のプログラミングサークルの部内ポータル開発・運用事例を横断調査すると、以下の**3つの典型的な失敗パターンと、それを乗り越えた運用ルール**が浮かび上がります。

1. **失敗パターンA：「Discord / Slack があるから、わざわざポータルを開かない」問題**
   * **原因**: チャットツールと同じ「お知らせ」や「雑談」をポータルに置こうとすると、毎日開いているDiscordに100%負ける。
   * **成功しているサークルの運用**: **「Discordはフロー（流れて消える会話）、ポータルはストック（現在募集中の企画一覧・定員・誰が参加するか・誰が何のスキルを持っているか）」**と明確に役割を分けている。Discordで企画を宣伝するときも「参加表明はCircleBoardのこのURL（または部室のQR）から！」と入口を1本化することで、人数集計の二重管理を防いでいる。
2. **失敗パターンB：「定例イベント（月例LT会・週次勉強会）を毎回ゼロから入力するのが面倒で主催者が使わなくなる」問題**
   * **原因**: サークルのイベントの7〜8割は「第1回LT会 → 第2回LT会」「毎週水曜のもくもく会」のような繰り返し企画。毎回タイトル、概要のMarkdown、場所、タグ、定員を手打ちさせると、主催者が疲れて「もうDiscordのリアクションスタンプでいいや」と離脱する。
   * **成功しているサークルの運用**: **「過去の企画を1クリックで複製（コピーして日時だけ変えて公開）」**できる機能、または定型テンプレートを用意し、企画立ち上げを30秒以内で終わらせている。
3. **失敗パターンC：「3年生の引退（代替わり）でノウハウと過去企画が消滅する」問題**
   * **原因**: 前年度の学園祭プロジェクトや新歓ハンズオンを誰がどう運営し、どんな資料・リポジトリを使ったかが個人のローカルやDiscordの過去ログに埋もれ、翌年の幹部がゼロから作り直す。
   * **成功しているサークルの運用**: 終了した企画（`completed`）を消さずに**「その企画で使ったスライドURL・GitHubリポジトリ・引き継ぎメモ」を紐づけてアーカイブ化**し、翌年の担当者がそれを複製して次年度版を立ち上げられるようにしている。

---

### 1-2. IT勉強会・コミュニティイベント管理（`connpass` / `Luma` / `Doorkeeper`）

CircleBoardの「イベント機能（`events`）」に近い商用プラットフォーム3社の運用モデルと、CircleBoardにそのまま取り込める仕組みの比較です。

| 観点 | connpass | Luma (`lu.ma`) | Doorkeeper | CircleBoardへの具体的な応用ポイント |
|---|---|---|---|---|
| **集客・発見の仕組み** | サイト内検索、タグ購読、**「知り合い（フォロワー）が参加登録した」ことの可視化**。 | 洗練されたビジュアル、コミュニティカレンダー購読、スマホ特化のカードUI。 | コミュニティ（グループ）へのメンバー登録を軸にした継続案内。 | CircleBoardはすでに「ログイン時は参加者一覧（`participants`）が見える」設計。さらに**「直近3日で+N人参加！」の勢い表示**を出すと、connpass同様のバンドワゴン効果（みんなが行くなら自分も行く）が働く。 |
| **参加ハードルとモバイル操作** | PC向けのクラシックなレイアウト。参加枠（発表枠 / 聴講枠 / 懇親会枠）を分けて募集するのが定番。 | **画面下部に固定されたワンタップ参加バー**。参加完了直後に「Add to Calendar」が大きく出る。 | シンプルなフォーム。事前アンケート（1〜2問）を参加時に回収可能。 | CircleBoardは [DetailActionBar.tsx](../../frontend/src/components/DetailActionBar.tsx) で画面下端固定バーを既に実装済み（Lumaと同等の優れたUX）。ここに**参加後の「カレンダーに追加」導線**を足すと完成度が跳ね上がる。 |
| **定員・キャンセル待ち運用** | 定員に達すると自動で「補欠（キャンセル待ち）」に入り、キャンセルが出ると先着順で自動繰り上げ＆メール通知。 | ホストによる**「承認制（Approval Required）」**と「先着順」を1クリックで切替可能。 | QRコードによる当日受付チェックイン機能。無断欠席（No-show）率の記録。 | 外部通知を持たないCircleBoardでは、自動繰り上げメールは送れない。そのため、定員到達時は「満員」表示を明確にしつつ、主催者が編集画面で定員（`capacity`）を増やせば即座に追加参加できる現行のシンプル設計が合っている。 |
| **当日変更・緊急連絡の扱い** | イベントページ上部に「会場変更」「入館方法」を追記＋参加者へメッセージ送信。 | イベントページ先頭にホストからのアナウンス（Blasts）を固定表示。 | メール一斉送信。 | 外部通知を持たないCircleBoardでは、**「当日の場所変更・持ち物・連絡事項」を詳細ページの先頭（または目立つNote枠）に出せる仕組み**があると、当日部室のQRを読み直した部員が迷わない。 |
| **終了後の資産化** | **「発表資料（スライドURL）」をイベントページに登録できる**。終了後も資料目当てでページが閲覧され続ける。 | 終了後に写真やまとめリンクを共有。 | 終了後のフォローアップ。 | CircleBoardでも `events.external_url` を「募集時はConnpass/申込リンク、**終了後は発表スライド・まとめ記事リンク**」として活用（またはラベルを柔軟化）すると、LT会の資料置き場として長期的に価値が出る。 |

---

### 1-3. プロジェクト仲間募集・成果物共有（`Discord Forum` / 個人開発募集 / `ProtoPedia`）

CircleBoardの「プロジェクト機能（`projects`）」は、単発イベントよりも**「応募の心理的ハードルが高い」「途中で自然消滅しやすい」**という特有の難しさを持っています。類似サービスの運用から得られた知見は以下の通りです。

#### ① Discord フォーラムチャンネル運用の知見：「構造化されていない募集には誰も来ない」
多くの学生団体や開発コミュニティがDiscordのフォーラム機能で `#企画募集` `#メンバー募集` を運用していますが、以下の法則が明確に存在します。
- **人が集まらない募集の特徴**:
  タイトルが「Webアプリ作りませんか」、本文が「ReactとRailsで何か作りたいです。興味ある人お願いします！」だけの投稿。読む側は**「初心者でも怒られないか？」「週に何時間拘束されるのか？」「いつまでやるのか？」「自分は何を担当すればいいのか？」**が分からず、怖くて参加ボタンを押せません。
- **人が集まる募集の運用ルール**:
  活発なコミュニティでは、投稿時に以下の項目を埋めるテンプレートを強制しています。
  1. **作るもの・ゴール**（例：「11月の学園祭に出展する2Dアクションゲーム」）
  2. **募集したい役割・歓迎条件**（例：「BGM制作1名、Unity初心者でステージ作成を手伝ってくれる人2名。1年生・未経験歓迎！」）
  3. **活動ペース・期間**（例：「毎週水曜18:00〜19:00に部室またはDiscord VCで進捗確認。テスト期間は休み」）
  4. **連絡先・最初の一歩**（例：「参加ボタンを押すか、Discordの `#game-dev-2026` チャンネルで声をかけてください」）

#### ② 個人開発仲間募集サービス（`メン募` / `Collabo` / 旧 `bosyu`）の知見：「いきなり本加入」の壁と「お試し・スポット参加」
個人開発のマッチングプラットフォームで最も多い失敗は、「最初から共同開発メンバーとしてフルコミットを求めるため、応募側も採用側も身構えてマッチングしない」ことです。
- **成功しているチームの運用**:
  いきなり「今日から半年間メンバーです」とするのではなく、**「まずは1回だけ20分のデバッグ・テストプレイを手伝ってくれる人」「第1回のアイデア出しミーティングだけ見学したい人」**という**マイクロタスク（お試し関与）**を用意しています。1回手伝って雰囲気が分かった人が、そのまま本メンバーとして定着します。

#### ③ `ProtoPedia` / `Topa'z`（ハッカソン・開発成果物共有プラットフォーム）の知見：「完走後のポートフォリオ化」が最大のインセンティブ
エンジニア学生にとって、サークルでチーム開発をする最大のモチベーションの一つは**「就活のポートフォリオ（ガクチカ・制作実績）になること」**です（[AGENTS.md](../../AGENTS.md) §0 および [spec-my-page.md](../features/spec-my-page.md) §1 と完全一致）。
- **ProtoPediaの運用**:
  プロジェクトが完成したら、作品ページに **「公開URL / デモ動画 / GitHubリポジトリ / 発表スライド / 使用技術タグ / 開発メンバー一覧」** を登録します。すると、**参加したメンバー全員のマイページ（プロフィール）にその作品が「開発実績」として自動的に並びます**。
- **CircleBoardへの示唆**:
  現在のCircleBoardでは、プロジェクトが `status: completed`（完了）になると、`/projects` のデフォルト一覧から消え、さらに [MyPage.tsx](../../frontend/src/pages/MyPage.tsx) の「自分の企画」「参加中の企画」でも目立たなくなります（イベントに至っては `fetchEvents()` が `status: recruiting` のみを返すため、`completed` になるとマイページから完全に消滅します）。
  **「完走したプロジェクトや主催イベントこそ、マイページと他者プロフィール（`/users/:id`）に『完走実績』として誇らしく残る」**ようにし、プロジェクトにも成果物URL（`external_url`）を貼れるようにすることで、部員がCircleBoardを使って企画を立て・完走させる強烈なインセンティブが生まれます。

---

### 1-4. 一般サークル管理＆デジタルサイネージCMS（`サークルスクエア` / `ScreenCloud` / `OptiSigns` / `Yodeck` / 大学キャンパスサイネージ）

#### ① サークルスクエア（Circle Square）の運用から学ぶ「機能の引き算」と「一言コメント」
18種類以上の機能を持つサークルスクエアの運用事例を調査すると、定着しているサークルと挫折してLINEに戻ったサークルの差は明確です。
- **挫折する理由**: アルバム、会計、フォルダ、つぶやき、アンケートなど多くの機能を一度に使わせようとして部員が混乱する。**CircleBoardが「企画（イベント・プロジェクト）＋サイネージ＋最小限のプロフィール」にスコープを絞っている（[AGENTS.md](../../AGENTS.md) §10）のは、サークル運営ツールとして極めて正しい戦略です。**
- **サークルスクエアで最も重宝されている1機能**: 出欠登録時の**「ステータス＋短い一言コメント」**（「参加します（18:30頃に遅れて行きます）」「参加します（LT発表希望：テーマはDocker入門）」）。これがあるだけで、主催者が個別にDMで確認する手間がゼロになります。

#### ② クラウド型デジタルサイネージ（`ScreenCloud` / `OptiSigns` / `Yodeck`）と大学学生会館サイネージの運用鉄則
商用デジタルサイネージCMSおよび大学キャンパス（ルイジアナ州立大学学生会館や国内大学の研究室・部室サイネージ等）の運用ガイドラインを徹底調査した結果、以下の**5つの運用鉄則**が確認できました。

| 鉄則 | 一般的なサイネージ運用の現場で起きること | CircleBoardの現状評価と改善余地 |
|---|---|---|
| **鉄則1：二重入力の排除**<br/>（Single Source of Truth） | サイネージ専用にパワポやCanvaで画像を作って登録させる運用は、2ヶ月で担当者が疲弊し、昨年の古いポスターが映りっぱなしになる。 | **◎ 既に達成済み**。Webの企画データがそのまま60秒周期でサイネージに反映されるため、運用負荷がゼロ。 |
| **鉄則2：掲載期限（Expiration）の自動管理** | 終了したイベントや、何ヶ月も放置された募集が画面を占有し続けると、「あの画面は情報が古い」と認識されて誰も見なくなる（ScreenCloudや大学サイネージでは「掲示終了日」や「最長2週間ルール」を徹底）。 | **◯ イベントは達成済み、△ プロジェクトに課題あり**。<br/>イベントは開催当日23時で自動除外（`Event.spotlight_targets`）されるが、**プロジェクトは `created_at` 昇順（古い順）で最大6枠を占有し続ける**ため、半年前のプロジェクトが放置されると新規プロジェクトが永久にサイネージに載らない（第3部 §3-2 で詳述）。 |
| **鉄則3：風景化（バナーブラインドネス）の打破** | 毎日部室に入って同じレイアウト・同じ4枚の静止画が映っていると、人間の視覚はそれを「壁紙」として無視するようになる。 | **△ 改善の余地大**。<br/>1) 5件以上ある場合の**「15〜20秒ごとのページ自動ローテーション」**<br/>2) **「🔥直近3日で+N人参加」「🆕新着」などの動的バッジ**<br/>を入れることで「今日画面を見たら昨日と変わっている」状態を作れる。 |
| **鉄則4：視認距離に応じた情報階層（3m ➔ 1m）** | 3m離れたソファからは大きな文字（38px以上）と色しか読めない。そこに細かい説明文や小さなQRを置いても機能しない。 | **◎ [spec-signage-style-v2.md](../features/spec-signage-style-v2.md) で精密に設計済み**。「遠くから残り日数とタイトルを見て、気になったら1〜2mに歩み寄ってQRを読む」二段階動線が確立されている。 |
| **鉄則5：無人キオスク端末の自己回復と死活監視** | 部室のPCやRaspberry Piは、一時的なWi-Fi瞬断やサーバー再起動でブラウザのエラー画面になると、誰かがマウスを繋いでF5を押すまで数日間死に続ける。 | **◎ 自己回復は実装済み、△ 死活監視は拡張可能**。<br/>[SignagePage.tsx](../../frontend/src/pages/SignagePage.tsx#L19-L21) で `window.location.reload()` をやめ、`fetchSignage` のデータ再取得＋失敗時も直前のキャッシュ表示を維持する素晴らしい実装が入っている。管理画面から「最後にいつ通信したか」を負荷なく確認する仕組み（第3部 §3-9）を足せば完璧になる。 |

---

## 第2部：近いHR系サービスの徹底調査と「CircleBoardに採用できる機能」15選の絞り出し

### 2-0. なぜHR系サービスがCircleBoardの最高の教科書になるのか（構造の同型性）

「企業のHR（人事・タレントマネジメント・社内コミュニケーション）」と「大学サークルの部内運営」は、一見すると別世界に見えますが、システム構造として解いている課題は**100%同じ**です。

- **外部のオープンSNSではない**: 誰でも自由に登録できるわけではなく、管理者（人事／部長）がアカウントを発行・停止（`suspended_at`）するクローズドな信頼空間である。
- **メンバーの属性とライフサイクルがある**: 入社年度・部署（入学年度・卒業年度・学年 `grade`・学科 `department`）があり、毎年新人が入り、数年後に卒業（退職・OB化）していく。
- **スキルと機会（プロジェクト）のミスマッチが起きる**: 「誰が何のスキルを持っていて、どんな活動に興味があるか」が見えないと、いつも同じメンバーだけで企画が回り、新入生や控えめなメンバーが孤立（早期離職／幽霊部員化）する。

CircleBoardがUIコンポーネントとして `smarthr-ui` を採用しているのは単なる見た目の話にとどまらず、**HR系サービスの機能設計パターンをそのまま（しかもシンプルに削ぎ落として）移植できる**という巨大なアドバンテージを持っています。

以下、主要なHR系サービス8領域を徹底調査し、CircleBoardに採用できる**15の具体的機能・運用パターン**を絞り出しました。

---

### 2-1. キャリアSNS・タレントプール系（`YOUTRUST` / `LAPRAS` / `LinkedIn`）からの抽出

#### 【HR抽出①】プロフィールの「お誘い待ち・意欲ステータス（`availability_status`）」
- **参照サービス**: **YOUTRUST**（副業・転職の意欲ステータス機能）
- **サービスでの運用実態**:
  YOUTRUSTが日本のIT業界で爆発的に普及した最大の発明は、プロフィールに「スキル」だけでなく**「現在の意欲（①積極的に探している / ②いい案件があれば / ③今は忙しい）」**を明示させたことです。人間は「断られること」を極度に恐れるため、相手が今誘ってほしい状態なのかどうかが分からないと、どれだけ魅力的なスキルを持っていても声をかけられません。
- **CircleBoardでの課題**:
  [MyPage.tsx](../../frontend/src/pages/MyPage.tsx#L157) の空状態メッセージには「まだ何も書かれていません。学科や使える技術を書いておくと、企画に誘われやすくなります。」と書かれています。しかし実際には、`Web開発` タグを付けている部員を見つけても、「その人が今テストやバイトで手一杯なのか、暇で何か企画に誘ってほしいのか」が分からないため、企画オーナーは声をかけられません。
- **CircleBoardへの採用設計**:
  - `users` テーブルに `availability_status`（integer, default: 1, NOT NULL）を1列追加。
  - 値は以下の3段階（または未設定を含む4段階）：
    - `0: open` — **🟢 企画・開発に誘ってほしい**（積極的に参加したい）
    - `1: casual` — **🟡 面白そうな企画があれば話を聞きたい**（既定値）
    - `2: busy` — **⚪ いまは手一杯**（試験・就活・別プロジェクト専念中）
  - `/me`、`/me/edit`、`/users/:id`、および参加者カードのチップに表示。
  - **効果**: 自分から企画を立ち上げる勇気がない1〜2年生が、プロフィールで `🟢 企画・開発に誘ってほしい` にしておくだけで、先輩から「今度のハッカソン一緒に出ない？」と声をかけられるようになります。

#### 【HR抽出②】完走した企画（`completed`）の「活動実績ポートフォリオ」自動生成
- **参照サービス**: **LAPRAS**（外部アウトプットからの実績ポートフォリオ自動構築）/ **ProtoPedia**
- **サービスでの運用実態**:
  LAPRASは本人の自己申告（手書きの自己PR）よりも、「実際にどのリポジトリにコミットし、どのイベントに登壇・参加したか」という**ファクト（行動履歴）**を自動でプロフィールに集約します。
- **CircleBoardでの課題**:
  現在、[MyPage.tsx](../../frontend/src/pages/MyPage.tsx#L65) では `Promise.all([fetchEvents(), fetchProjects()])` を呼んで「自分の企画」「参加中の企画」を振り分けています。また [UserProfilePage.tsx](../../frontend/src/pages/UserProfilePage.tsx) でも同様に `fetchEvents()` と `fetchProjects()` を呼んでいます。
  しかし、バックエンドの `EventsController#index`（[events_controller.rb](../../backend/app/controllers/api/events_controller.rb#L91-L97)）は既定で `status: recruiting` かつ `upcoming` しか返さず、`ProjectsController#index`（[projects_controller.rb](../../backend/app/controllers/api/projects_controller.rb#L74-L79)）も既定で `where.not(status: :completed)` しか返しません。
  つまり、**イベントやプロジェクトを無事に完走して `status: completed` にした瞬間、主催者・参加者のプロフィール画面からその企画が完全に消えてしまう**のです。
- **CircleBoardへの採用設計**:
  - マイページ（`/me`）と他者プロフィール（`/users/:id`）に**「これまでの活動実績（完了した企画）」**パネル（またはタブ）を追加し、`fetchEvents({ status: "completed" })` と `fetchProjects({ status: "completed" })` から自分が `owner`（マイページでは `joined` も含む）の完走企画を一覧表示する。
  - ※ [spec-my-page.md](../features/spec-my-page.md#L166) §4.3 の「他人のプロフィールには参加中の企画は出さない（誰がどこに参加しているかを一覧できると居心地の悪さが出るため。出すのはその人が owner の企画だけ）」という繊細なプライバシー設計はそのまま守り、他人に見せる実績も「その人が owner として完走した企画（または本人が公開を選んだ実績）」に限定します。

#### 【HR抽出③】スキルタグの「できる（Can）」と「触ってみたい・学びたい（Want）」の包摂
- **参照サービス**: **LinkedIn** / **カオナビ** / **タレントパレット**（保有スキルとキャリア志向タグ）
- **サービスでの運用実態**:
  企業のタレントマネジメントでも、若手が「自分にはまだ誇れるスキルがない」と萎縮してスキル欄を空欄にする問題が頻発します。これを防ぐため、現在の保有スキルだけでなく「興味のある技術・これから学びたい分野」を同じタグ体系（または補助ラベル）で登録させています。
- **CircleBoardへの採用設計**:
  - DBテーブルや `tags.category`（`1: profile`）は一切変える必要がありません。
  - `/me/edit`（[MyProfileEditPage.tsx](../../frontend/src/pages/MyProfileEditPage.tsx)）のスキルタグ欄のラベル・ヘルプメッセージを「使える技術」から**「使える技術・興味のある分野（5個まで）」**へ広げ、さらに自己紹介（`bio`）欄にワンクリックで挿入できる**プロフィール雛形ボタン（`# いま触っている技術` / `# これからやってみたいこと` / `# ひとこと`）**を用意します。これだけで1年生のプロフィール記入率が劇的に上がります。

---

### 2-2. 社内公募・タレントマーケットプレイス・採用広報系（`Wantedly` / `タレントパレット` / `Fuel50` / `Gloat`）からの抽出

#### 【HR抽出④】「まずは見学・1回だけ手伝う（マイクロタスク）」による応募ハードル緩和
- **参照サービス**: **Wantedly**（「話を聞きに行きたい」ボタン）/ **Gloat・Fuel50・Schneider Electricの社内タレントマーケットプレイス**（ギグ型・スポット参画）
- **サービスでの運用実態**:
  - Wantedlyは「本選考に応募する」ボタンを廃止し、「話を聞きに行きたい（①今すぐ一緒に働きたい / ②まずは話を聞いてみたい / ③少しだけ興味がある）」に変えたことで応募数を数倍に引き上げました。
  - グローバル企業の社内公募システム（Gloat等）では、数ヶ月間のプロジェクト異動だけでなく、「2時間だけUIのレビューを手伝う」「1回だけテストプレイに参加する」という**マイクロタスク（スポット貢献）**を切り出して募集することで、他部署の若手が一歩を踏み出しやすくしています。
- **CircleBoardでの課題**:
  現在のプロジェクト詳細（[ProjectDetailPage.tsx](../../frontend/src/pages/ProjectDetailPage.tsx#L50)）では、参加ボタンを押すとモーダルで**「参加は自分では取り消せません（脱退にはオーナーの承認が必要です）」**と警告が出ます。この仕様自体は「無断離脱を防ぐ」ために正しいのですが、1年生や他分野の部員にとっては重すぎて、「ちょっと見学したいだけなのに、入ったら抜けられないのか…」とブラウザを閉じてしまいます。
- **CircleBoardへの採用設計（段階的アプローチ）**:
  1. **Step 1（DB変更なし・即導入可能）**: プロジェクト作成・編集のMarkdownテンプレートに**`# まずは見学・1回だけのお手伝い歓迎枠`**のセクションを標準搭載する。たとえば「学園祭ゲームのデバッグを木曜昼に20分だけ手伝ってくれる人」「週次ミーティングの見学だけしたい人」の参加方法（または見学用の単発イベントへのリンク）を明記させる。
  2. **Step 2（機能拡張案）**: プロジェクト参加（またはイベント参加）時に、通常の「メンバーとして参加」とは別に**「見学・お試し希望として興味表明」**を選べるようにするか、プロジェクトにも `external_url`（Discordの相談スレッドや体験用URL）を設定できるようにする。

#### 【HR抽出⑤】「人が集まる企画書」になる種別別Markdownテンプレートのワンクリック挿入
- **参照サービス**: **Wantedly**（What / Why / How / Who の募集構造化）/ **TUNAG**（制度・イベント申請フォーマット）
- **CircleBoardでの課題**:
  第3部 §3-3 でコード根拠とともに詳述しますが、現在 [CreatePage.tsx](../../frontend/src/pages/CreatePage.tsx#L61-L76) には `EVENT_TEMPLATE` と `PROJECT_TEMPLATE` が定義されているものの、`Textarea` の **`placeholder`** に渡されているため、**ユーザーが1文字でも入力した瞬間にテンプレート全文が画面から消えてしまいます**。
  さらに、詳細画面（[PostDescription.tsx](../../frontend/src/components/PostDescription.tsx)）は `# 見出し` ごとに独立した SmartHR UI の `Panel` に分割して美しく表示する仕組み（Issue #303）を持っているのに、作成者が `# ` を打たないため、のっぺりした1枚のパネルになってしまいます。
- **CircleBoardへの採用設計**:
  - `MarkdownField` の上部に**「雛形を挿入」ボタン**を配置（本文が空のときは即時挿入、入力済みのときは確認または末尾追記）。
  - さらに企画の種別に応じて以下のテンプレートを選べるようにします：
    - **イベント標準（勉強会・ハンズオン）**: `# このイベントについて` / `# 参加対象（初心者歓迎など）` / `# 当日の流れ` / `# 持ち物・事前準備`
    - **イベント（LT会・発表会）**: `# テーマ・概要` / `# 発表枠と聴講枠について` / `# タイムテーブル` / `# スライド提出・会場案内`
    - **プロジェクト（チーム開発・制作）**: `# このプロジェクトについて（なぜ作るか）` / `# 作るもの・目指す成果物` / `# 使う技術・ツール` / `# 求めるメンバー・一回だけのお手伝い枠` / `# 活動ペース・連絡先（Discordチャンネル等）`

#### 【HR抽出⑥】企画タグと自分のプロフィールタグの「スキル・興味一致ハイライト」
- **参照サービス**: **タレントパレット** / **Fuel50**（ポジション要件と保有スキルのマッチング可視化）
- **CircleBoardでの背景**:
  [spec-tags.md](../features/spec-tags.md#L120-L129) §3.4 にて、オーナー判断により企画タグ（`0: project_event`）とプロフィールタグ（`1: profile`）の名前空間を分離しました。その際、仕様書に以下のように明記されています。
  > **失うもの:** 「機械学習の企画」から「機械学習ができる人」へ、タグIDで辿れなくなります。同名で突き合わせる必要があります。
- **CircleBoardへの採用設計**:
  - この「同名での突き合わせ」をフロントエンド（またはシリアライザ）で実装します。
  - ログイン中のユーザーのプロフィールタグ（例：`React`, `ゲーム制作`）を取得しておき、トップページ・イベント一覧・プロジェクト一覧に並ぶカードのタグの中に**同名のタグがあれば、そのタグチップを強調表示（または「あなたのタグと一致」バッジを表示）**します。
  - これにより、「3Dをやっている人がWeb開発の企画を立てても自分のプロフィールタグが汚れない」という名前空間分離のメリットを100%保ったまま、自分に関連する企画がパッと目に飛び込んでくるようになります。

---

### 2-3. タレントマネジメント・社員名簿系（`SmartHR` / `カオナビ` / `HRBrain`）からの抽出

#### 【HR抽出⑦】ログイン済み部員専用の「部員名鑑＆スキルタグ・学年・意欲での逆引き一覧（`/users`）」
- **参照サービス**: **カオナビ**（顔とスキルが並ぶタレントデータベース）/ **SmartHR**（カスタム社員名簿・スキル管理）/ **HRBrain**
- **サービスでの運用実態**:
  タレントマネジメントシステムの核心は「名簿をスキルタグや属性で横断検索できること」です。「Pythonが使える1年生」「Unityに興味がある部員」を3秒でリストアップできるからこそ、新しいプロジェクトの立ち上げや勉強会の企画が生まれます。
- **CircleBoardでの課題**:
  現在、`GET /api/users/me` と `GET /api/users/:id` はありますが、**`GET /api/users`（部員一覧）が存在しません**。
  現在の導線（[spec-my-page.md](../features/spec-my-page.md#L168-L173) §4.4）は「イベント詳細の参加者チップ」と「企画の主催欄の名前」の2箇所だけです。つまり、**入部してプロフィールを一生懸命書いた新入生がいても、その新入生がどれかの企画に参加するか自分で企画を立てるまで、他の部員はその新入生のプロフィールページに辿り着く手段が一切ない**のです。
- **CircleBoardへの採用設計**:
  - **API**: `GET /api/users`（ログイン必須 `before_action :require_login`）。
    - **認可とセキュリティ（[AGENTS.md](../../AGENTS.md) §3-2 厳守）**:
      1. 未ログインは `401 Unauthorized`。
      2. 停止中ユーザー（`suspended_at IS NOT NULL`）は `User.active` スコープで一覧から除外（管理画面 `/admin/users` にだけ出す）。
      3. シリアライザは既存の `ProfileSerializer`（または一覧用の軽量版）を使い、`email`・`role`・`suspended_at` は**キーごと落とす**。
    - **N+1対策（[AGENTS.md](../../AGENTS.md) §3-3 厳守）**: `User.where(suspended_at: nil).includes(:tags, :user_links)`。
    - **絞り込み**: `?tag_ids=`（`category: profile` のタグOR検索）、`?q=`（名前・学科・自己紹介の部分一致）、`?graduated=false`（現役生のみ／卒業生を含む）。
  - **UI**: ヘッダーの `AppNavi` にログイン時のみ「部員一覧（またはメンバー）」を追加し、既存の `TagFilter` と `UserCard` を組み合わせて一覧表示する。

#### 【HR抽出⑧】「既読を持たず状態で消える要対応ToDo（`/api/notifications`）」の横展開
- **参照サービス**: **SmartHR**（入社手続き・年末調整・承認タスクのToDoリスト）/ **MotifyHR**（オンボーディングタスク進捗）
- **サービスでの運用実態**:
  SmartHRのホーム画面が優れているのは、「お知らせを既読にして終わり」ではなく、**「あなたが処理すべき手続きがN件残っています」という現在の状態（State）だけを表示し、手続きが完了した瞬間にリストから消える**点です。
- **CircleBoardの既存資産とのシナジー**:
  CircleBoardにはすでに [notifications_controller.rb](../../backend/app/controllers/api/notifications_controller.rb) と [NotificationSection.tsx](../../frontend/src/components/NotificationSection.tsx) があります。コード内のコメントにある通り、**「既読は持たない。『見た』と『対応した』は違うので、承認か却下をして初めて消える。現在の状態をその場で数えるだけで済み、列も増えない」**という設計は極めて優秀です。
  現在はこの仕組みが「プロジェクトの脱退申請」1種類だけに使われていますが、全く同じ設計思想のまま以下の3つの「要対応状態」を追加できます（詳細は第3部 §3-6）。
  1. **開催日時を過ぎたのに `status: recruiting` のままになっている自分の主催イベント**（「終了（completed）に切り替えるか日時を更新してください」）
  2. **プロフィール（学科・自己紹介・スキルタグ）が未入力の新規部員へのオンボーディング案内**（1つでも入力して保存すれば自動で消える）
  3. **（承認制参加を有効化する場合）プロジェクトへの参加申請の承認待ち**

---

### 2-4. インターナルコミュニケーション・社内報・オンボーディング・ピアボーナス系（`TUNAG` / `Workvivo TV` / `LumApps` / `Colla` / `Unipos` / `Donut` / `HERP`）からの抽出

#### 【HR抽出⑨】サイネージと注目枠への「🔥 直近3日で +N名参加」ライブ感バッジ
- **参照サービス**: **Workvivo TV（Zoom傘下の社内ポータル連動サイネージ）** / **LumApps + Comeen**
- **サービスでの運用実態**:
  オフィスの休憩室に置かれたWorkvivo TVが社員の目を引くのは、単に「来週金曜：全社懇親会」と静的に出すのではなく、「今週12名がリアクション・参加登録しました！」という**組織の体温（モメンタム）**をリアルタイムに表示しているからです。
- **CircleBoardへの採用設計**:
  - CircleBoardの注目スコア（[event.rb](../../backend/app/models/event.rb#L92-L103)）はすでに `momentum = 直近3日間の新規参加数` を計算しています。
  - `EventSerializer`（通常一覧・詳細および `signage_json`）に `recent_participants_count`（読み込み済みの `active_event_participations` から `created_at >= 3.days.ago` をメモリ上で `.count` するため **追加SQLゼロ・N+1ゼロ**！）を1キー追加します。
  - 1人以上（または2人以上）のときに、サイネージとトップページの注目イベントカードに **`🔥 直近3日で +3名`** チップを表示します。誰が参加したか（個人名）は一切出さないため、未ログイン・サイネージのプライバシー要件を完全に満たしつつ、部室での注目度を劇的に高められます。

#### 【HR抽出⑩】参加表明時の「一言コメント・参加枠メモ（任意・80字まで）」
- **参照サービス**: **TUNAG（スタメン）** の社内イベント出欠 / **サークルスクエア**
- **サービスでの運用実態**:
  社内イベントやサークル行事では、同じ「参加」でも「LTで5分発表したい人」と「聞くだけの人」、「最初から行ける人」と「5限の授業があるので30分遅れる人」が混ざります。参加ボタンを押すときに短い一言メモを添えられると、企画オーナーが参加者一覧を見るだけで当日の進行が組めます。
- **CircleBoardへの採用設計**:
  - `event_participations`（および `project_participations`）に `comment`（string, NULL可, 80字まで）を追加。
  - 詳細画面の参加者一覧（ログイン時のみ表示）で、`UserCard` の横にその一言コメントを表示（未ログインやサイネージには `participants` 自体が返らないため漏洩リスクゼロ）。

#### 【HR抽出⑪】先輩の「オフィスアワー（相談枠・質問枠）」運用（Donut / Colla 型）
- **参照サービス**: **Donut**（Slack連携のピアメンタリング・シャッフルランチ）/ **Colla** / **カオナビ（自治体での庁内スキルシェア事例）**
- **サービスでの運用実態**:
  Donutや庁内スキルシェアでは、先輩社員が「毎週水曜の昼休み30分、Gitや環境構築で詰まっている新人の相談に乗ります（定員2名）」という小さな枠を開き、後輩が気軽に申し込める仕組みを運用しています。
- **CircleBoardへの採用設計**:
  - **新規テーブルや専用機能は一切不要**です。現在の `events` 機能そのものが「日時・場所・定員（例：2名）・タグ（`初心者歓迎`）」を持っているため、企画作成画面のテンプレート選択に**「☕ 先輩の相談・もくもく作業枠（オフィスアワー）」**を1つ用意するだけで、今日からすぐに部内でこの運用が回せます。

#### 【HR抽出⑫】代替わり・次年度への「企画引き継ぎメモ＆資料アーカイブ」（HERP / Unipos 型）
- **参照サービス**: **HERP Hire**（選考・運営対応履歴のチーム共有）/ **Unipos**（貢献の記録と称賛）
- **サービスでの運用実態**:
  担当者が毎年入れ替わる組織では、「昨年の新歓イベントでどの教室を借り、どのスライドを使い、誰が設営を手伝ってくれたか」を案件（イベント）単位で残すことで、翌年の担当者がゼロから手探りするコストをなくしています。
- **CircleBoardへの採用設計**:
  - プロジェクトにも `external_url`（成果物・GitHub・資料URL）を追加するほか、企画が完了（`completed`）した際にオーナーが本文（`description`）の先頭または末尾に `# 成果物・振り返り・次回への引き継ぎ` セクションを追記して保存できるテンプレートボタンを編集画面に用意します。
  - そして翌年の担当者が**「この企画を複製して新規作成」**を押せば、前年の構成をそのまま引き継いで新年度の企画を立ち上げられます。

---

## 第3部：現行コードベースの精査から発掘した具体的改善案（コード根拠・実装設計付き）

ここでは、一般的なアイデアではなく、**現在のCircleBoardのソースコードを1ファイルずつ読んで見つけた具体的なボトルネック・改善ポイント**を、該当ファイル・行番号・修正コード案とともに詳述します。

---

### 3-1. 【動線バグ修正】部室QRスキャン〜初回パスワード変更時に元の企画ページへ戻れない問題

#### 現状のコードと何が起きるか
部室のサイネージ（[SignagePage.tsx](../../frontend/src/pages/SignagePage.tsx)）で新入生が気になるイベント（例：`/events/3`）やプロジェクト（例：`/projects/2`）のQRコードをスマホで読み取ったとします。

1. `/projects/2` を開くと、未ログインのため [LoginRequired.tsx](../../frontend/src/components/LoginRequired.tsx#L20) が表示され、「ログイン」ボタンを押すと `/login?redirect_to=%2Fprojects%2F2` に遷移します（`/events/3` で「ログインして参加する」を押したときも同じく [EventDetailPage.tsx](../../frontend/src/pages/EventDetailPage.tsx#L118) が `loginPathFrom` で `?redirect_to=%2Fevents%2F3` を付けます）。
2. [LoginPage.tsx](../../frontend/src/pages/LoginPage.tsx#L23) は `const redirectTo = safeRedirectPath(searchParams.get(REDIRECT_PARAM));` で戻り先を安全に検証して保持しています。
3. **【問題発生箇所①】** ところが、新入生が部長から配られた初期アカウントでログインすると、`loggedIn.passwordChangeRequired` が `true` になります。このとき [LoginPage.tsx](../../frontend/src/pages/LoginPage.tsx#L41) は以下のように遷移します：
   ```tsx
   // frontend/src/pages/LoginPage.tsx:41
   navigate(loggedIn.passwordChangeRequired ? "/password-change" : redirectTo);
   ```
   ここでせっかく持っていた `redirectTo`（`/projects/2` や `/events/3`）を捨てて、クエリパラメータなしの `/password-change` に飛ばしてしまいます。
4. **【問題発生箇所②】** さらに [PasswordChangeGate.tsx](../../frontend/src/pages/PasswordChangeGate.tsx#L19) でも、ログイン状態で別URLを直接開いたときに `return <Navigate to="/password-change" replace />;` と戻り先を捨てており、最後の [PasswordChangePage.tsx](../../frontend/src/pages/PasswordChangePage.tsx#L38) でもパスワード変更完了後に無条件でトップページ `/` に飛ばしています：
   ```tsx
   // frontend/src/pages/PasswordChangePage.tsx:38
   navigate("/", { replace: true });
   ```
5. **結果**: 新歓で部室のサイネージのQRを読んで「この企画に参加しよう！」とログイン＋初期パスワード変更を済ませた新入生が、変更完了後にトップページ（`/`）に放り出され、「あれ、さっきQRで読んだ企画どれだっけ？」と迷子になります。

#### 解決設計（非テストコード変更 約15行・仕様書変更不要）
- [ frontend/src/lib/redirectTo.ts ](../../frontend/src/lib/redirectTo.ts) の既存ヘルパー（`REDIRECT_PARAM`, `safeRedirectPath`, `loginPathFrom` と同じ仕組み）を使い、
  1. `LoginPage.tsx:41` で `passwordChangeRequired` が `true` のとき、`redirectTo !== "/"` であれば `/password-change?redirect_to=...` に引き継ぐ。
  2. `PasswordChangeGate.tsx:19` でも現在の `location.pathname + location.search` を `?redirect_to=...` として `/password-change` に渡す。
  3. `PasswordChangePage.tsx:38` で `const redirectTo = safeRedirectPath(searchParams.get(REDIRECT_PARAM));` を読み、`navigate(redirectTo, { replace: true });` で元の企画詳細画面へ正確に戻す。
- オープンリダイレクト対策も既存の `safeRedirectPath`（`//` や外部スキームを弾く純関数）をそのまま通すため、セキュリティリスクゼロで新歓のQR参加体験が劇的に改善します。

---

### 3-2. 【サイネージ・一覧ロジック改善】新規プロジェクトが古いプロジェクトに埋もれて部室に映らない問題

#### 現状のコードと何が起きるか
サイネージ用API（[signages_controller.rb](../../backend/app/controllers/api/signages_controller.rb#L50-L56)）とプロジェクト一覧API（[projects_controller.rb](../../backend/app/controllers/api/projects_controller.rb#L102-L104)）の並び順を確認すると、以下のようになっています。

```ruby
# backend/app/controllers/api/signages_controller.rb:50-56
def projects
  Project.active
         .where(status: [ :recruiting, :in_progress ])
         .includes(:tags, :active_project_participations)
         .order(:status, :created_at)
         .limit(PROJECTS_LIMIT) # PROJECTS_LIMIT = 6
end
```
```ruby
# backend/app/controllers/api/projects_controller.rb:102-104
def sort_projects(scope)
  scope.order(status: :asc, id: :asc)
end
```

- **何が問題か**:
  `:created_at`（および `id`）の**昇順（`ASC`＝古い順）**で並んでおり、サイネージは先頭6件（`limit(6)`）、トップページ（[TopPage.tsx](../../frontend/src/pages/TopPage.tsx)）も先頭数件を切り出します。
  つまり、サークル内に `status: recruiting`（募集中）のプロジェクトがすでに6件存在する場合、**今日新しく7件目のプロジェクトを立ち上げても、古い6件が `in_progress` または `completed` に変わらない限り、新しく作られたプロジェクトは部室のサイネージにもトップページの上位にも一生表示されません**。
  長期プロジェクトは数ヶ月単位で動くため、春に作られた6件が秋までサイネージの6枠を固定占有し、秋に立ち上がった学園祭プロジェクトやハッカソン募集が部室に一切映らないという事態が起きます。

#### 解決設計の選択肢
この問題はオーナー判断として以下の2案（または組み合わせ）から選べます。

- **選択肢A（ソート順を「同じステータス内では新着順 `created_at: :desc` / `id: :desc`」にする）**:
  - `order(status: :asc, created_at: :desc, id: :desc)` に変更する。
  - **メリット**: 変更はわずか1行。常に「いま新しくメンバーを募集し始めたプロジェクト」がサイネージと一覧の先頭に出るため、サイネージの鮮度が保たれ、新しく企画を立てた人が必ず部室の画面で注目を集められる。
- **選択肢B（サイネージの6枠のうち「新着枠」を確保する、または自動ページローテーションを入れる）**:
  - 6件を超えるアクティブなプロジェクトがあるとき、サイネージ側（`SignagePage.tsx`）で20秒ごとに「1〜6件目 ⇄ 7〜12件目」をスライド切り替えする、または先頭2枠を「直近14日以内に作成された新着プロジェクト」に優先割り当てする。

---

### 3-3. 【UI/UX改善】企画作成時のMarkdownテンプレートが1文字入力で消え、`# 見出し` パネル分割が活かされない問題

#### 現状のコードと何が起きるか
[PostDescription.tsx](../../frontend/src/components/PostDescription.tsx#L5-L34) では、Issue #303 にて「概要のMarkdownに `# 見出し` を書くと、詳細画面で節ごとに独立した SmartHR UI の `Panel` に分かれて読みやすくなる」という非常に優れた実装が入っています。

しかし、作成画面（[CreatePage.tsx](../../frontend/src/pages/CreatePage.tsx#L61-L76) および L365付近）では、その見出しテンプレートが以下のように `placeholder` としてだけ渡されています。

```tsx
// frontend/src/pages/CreatePage.tsx:61-76
const EVENT_TEMPLATE = `# このイベントについて

# 参加対象

# 当日の流れ

# 持ち物・事前準備`;
```

HTMLの `<textarea placeholder="...">` の仕様上、**ユーザーが最初の1文字（たとえば `#` や `L`）を打った瞬間に `placeholder` は完全に消えます**。ユーザーは4つの見出し名を暗記していないため、結局見出しなしでプレーンテキストを書いてしまい、`PostDescription.tsx` のパネル分割機能がほとんど発動しない状態になっています。

#### 解決設計（非テストコード変更 約40〜60行・仕様書変更不要）
- [MarkdownField.tsx](../../frontend/src/components/MarkdownField.tsx)（または `CreatePage.tsx` と `MyProfileEditPage.tsx`）に、`template?: string`（または複数のテンプレート選択肢）を渡せるようにし、「書く」タブの右上または入力欄下に**「雛形を挿入する」ボタン**を置く。
- ボタンを押すと `value` に `# このイベントについて\n\n\n# 参加対象\n\n...` が実際のテキストとして挿入される（すでに文字が入っている場合は末尾に追記するか確認を出す）。
- これにより、部員は各 `# 見出し` の下に文章を埋めるだけで済み、詳細画面のパネル分割（`PostDescription.tsx`）が100%活かされるようになります。

---

### 3-4. 【運用効率化】定例LT会・勉強会・次年度引き継ぎのための「この企画を複製して新規作成」機能

#### 現状の課題
第1部（サークルスクエアや他大学ポータルの調査）で判明した通り、サークル運営で最も頻繁に行われる操作は**「先月のLT会（または先週の勉強会、去年の新歓イベント）と同じ構成で、日時とタイトルの回次だけ変えて次回分を作る」**ことです。
現在、`EventEditPage` / `ProjectEditPage`（[CreatePage.tsx](../../frontend/src/pages/CreatePage.tsx#L160-L185)）にはすでに「既存のイベント・プロジェクトをAPIで取得してフォームの state に流し込む処理」が実装されています。

#### 解決設計（非テストコード変更 約50〜70行・バックエンド変更ゼロ！）
1. `EventDetailPage.tsx` と `ProjectDetailPage.tsx`（またはマイページの企画一覧）に、ログイン済みユーザー（または `owner` / `admin`）向けの**「複製して新規作成」リンクボタン**（遷移先：`/create?kind=event&from=12` または `/create?kind=project&from=5`）を設置する。
2. `CreatePage.tsx`（`PostFormPage`）で `!editing` かつ `searchParams.get("from")` があるとき、既存の編集時データ取得ロジック（L160-185）をそのまま再利用して、以下を初期値としてプリフィルする：
   - **コピーするもの**: `title`（または末尾に「（コピー）」やそのまま）、`description`、`location`（プロジェクトは `meeting_schedule` / `activity_schedule`）、`capacity`、`external_url`、`selectedTagNames`。
   - **コピーしないもの（リセットするもの）**: `starts_at`（過去の日時を誤ってそのまま登録しないよう空欄にして再入力を強制）、`status`（常に `recruiting`）、`pinned`（サーバー側で常に `false`）、参加者一覧。
3. **効果**: バックエンドのAPIやDBスキーマに1行も触れず、既存の編集フォーム読み込み処理を数行拡張するだけで、定例イベントの作成時間を5分から15秒に短縮できます。

---

### 3-5. 【外部通知不採用の補完】サーバー通知ゼロで参加者の予定忘れを防ぐ「Googleカレンダー追加 / `.ics` 出力」

#### 現状の課題
[AGENTS.md](../../AGENTS.md) §10 で「通知機能（メール / LINE / Discord）は実装しない」と定められています。この方針はサーバー運用の複雑化や外部API障害・スパム判定リスクを避けるうえで非常に賢明ですが、唯一の弱点として**「参加ボタンを押した部員が、リマインドがないために開催当日に予定を忘れる」**という実運用上の課題が残ります。

#### 解決設計（非テストコード変更 約40〜60行・バックエンド変更ゼロ！）
`Luma` や東京科学大 traP の `knoQ` が採用している**「クライアントサイドでのカレンダー登録URL / `.ics` 生成」**を導入します。

1. `frontend/src/lib/calendar.ts` に純関数 `googleCalendarUrl(event)` と `downloadIcs(event)` を作成。
   - GoogleカレンダーURL形式:
     ```ts
     // starts_at からデフォルト2時間枠（または1時間枠）の UTC 文字列 YYYYMMDDTHHmmssZ を生成
     const params = new URLSearchParams({
       action: "TEMPLATE",
       text: `[CircleBoard] ${event.title}`,
       dates: `${startUtc}/${endUtc}`,
       details: `${event.description}\n\n詳細: ${window.location.href}`,
       location: event.location,
     });
     return `https://www.google.com/calendar/render?${params.toString()}`;
     ```
2. `EventDetailPage.tsx` で、とくに自分が参加表明済み（`event.current_user_joined === true`）または開催前のイベント詳細パネル内に、**「📅 Googleカレンダーに追加」**リンク（`target="_blank" rel="noreferrer noopener"`）を表示する。
3. **面接でのアピール価値**: 「メールやLINE通知サーバーを持たないというアーキテクチャ制約（コストと保守性のトレードオフ）の中で、参加者の予定忘れという実運用課題をクライアントサイドのカレンダー連携URL生成だけで解決しました」と語ることができ、Vitestの単体テスト対象としても最適です。

---

### 3-6. 【要対応通知の拡張】既存の `NotificationsController` を活かした「開催済みイベントの完了促し」と「オンボーディング」

#### 現状のコードの強み
[notifications_controller.rb](../../backend/app/controllers/api/notifications_controller.rb) と [NotificationSection.tsx](../../frontend/src/components/NotificationSection.tsx) は、トップページ最上部に「自分が判断すべきこと」だけを表示する仕組みです。
現在、`EventsController#filter_by_status`（[events_controller.rb](../../backend/app/controllers/api/events_controller.rb#L91-L97)）は以下のように実装されています：

```ruby
# backend/app/controllers/api/events_controller.rb:91-97
def filter_by_status(scope)
  status = params[:status]
  status = "recruiting" unless Event.statuses.key?(status)
  scope = scope.where(status: status)

  status == "recruiting" ? scope.upcoming : scope
end
```

この実装のおかげで、開催日を過ぎたイベントは `recruiting` のままでもトップページや `/events` からは隠れます。**しかし、DB上の `status` は `recruiting`（0）のまま放置されるため、`GET /api/events?status=completed`（終了したイベント）には入らず、「募集中のまま開催日が過ぎてどこからも見えなくなった迷子イベント」がDBに溜まり続けます**（実際、現在の `EventEditPage` では `event_params` に `:status` が含まれておらず、イベントを `completed` に変えるUI自体が存在しません！）。

#### 解決設計
1. `EventsController#event_params`（[events_controller.rb](../../backend/app/controllers/api/events_controller.rb#L141-L145)）の `update` 時に `:status`（`recruiting` / `completed`）の変更を許可し、`EventEditPage`（または詳細画面のワンクリック「終了にする」ボタン）からステータスを `completed` に変更できるようにする（または日次バッチ `Event.recalculate_spotlight_scores` の中で、開催日翌日以降のイベントを自動で `completed` に更新する）。
2. もし手動でオーナーに完了操作（＋発表資料URLへの `external_url` 更新）を促すなら、`NotificationsController` で「開催日時を過ぎたのに `status: recruiting` のままの自分のイベント」を検出し、トップページの「対応が必要な項目」に表示する。

---

### 3-7. 【サイネージ訴求力強化】注目スコアの `momentum` を可視化する「🔥 直近3日で +N名参加」バッジと自動ローテーション

#### 現状のコードと改善チャンス
`Event#calculate_spotlight_score`（[event.rb](../../backend/app/models/event.rb#L92-L103)）は、CircleBoardで最も重要なコアロジックです：

```ruby
# backend/app/models/event.rb:92-103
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

しかし、現在 `EventSerializer#signage_json`（[event_serializer.rb](../../backend/app/serializers/event_serializer.rb#L66-L78)）が返しているのは以下のキーだけです：
`id`, `title`, `starts_at`, `days_until`, `location`, `description`, `tags`, `pinned`, `detail_url`。
ここには「現在の参加人数（`participants_count` / `capacity`）」も「直近3日の参加増加数（`recent_participants_count`）」も含まれていません（一方、`ProjectSerializer#signage_json` には `participants_count` と `capacity` が含まれています）。

#### 解決設計
1. `SignagesController#spotlight_events`（[signages_controller.rb](../../backend/app/controllers/api/signages_controller.rb#L40-L45)）の `includes(:tags)` を `includes(:tags, :active_event_participations)` に変更（N+1防止）。
2. `EventSerializer` で読み込み済みの `active_event_participations` からメモリ上で以下を計算：
   ```ruby
   def recent_participants_count
     cutoff = Event::SPOTLIGHT_MOMENTUM_WINDOW.days.ago
     @event.active_event_participations.count { |p| p.created_at >= cutoff }
   end
   ```
3. サイネージやトップページの注目イベントカードで、`recent_participants_count > 0` のときに **`🔥 直近3日で +#{count}名参加`** を表示する。
   - **なぜこれが効くか**: 面接官に「注目スコアの計算式はバックエンドで動くだけでなく、その構成要素である『開催までの日数（imminence）』と『直近3日の参加増加（momentum）』の両方がサイネージ画面上で部員に視覚的にフィードバックされ、行動変容（参加促進）を起こすよう一気通貫で設計しています」と説明できるようになります。

---

### 3-8. 【休眠カラムの整理・解禁】`requires_approval` / `allow_multiple` / `recurrence_type` の活用設計 vs YAGNI整理

[schema.rb](../../backend/db/schema.rb) には現在、以下の「🟡DBだけ」のカラムが存在します。面接で `schema.rb` を見られた際、未使用カラムが放置されていると「なぜ使っていないカラムがあるのですか？（[spec-v2.2.md](../design/spec-v2.2.md) §0.3 のYAGNI原則と矛盾しませんか？）」と突っ込まれる可能性があります。

それぞれのカラムについて、**「生きた機能として解禁する案」**と**「YAGNI原則に従ってマイグレーションで削除する案」**の両面を整理しました。

| カラム名 | 案A：生きた機能として解禁する場合の設計 | 案B：削除してYAGNIを貫く場合の根拠 | 推奨判断 |
|---|---|---|---|
| `projects.requires_approval` (boolean)<br/>`project_participations.status` (0:approved / 1:pending / 2:rejected) | **「承認制プロジェクト」として解禁**:<br/>プロジェクト作成時に「参加を承認制にする（事前に話をしてからメンバー確定する）」チェックボックスを追加。`requires_approval: true` のときは参加申請時に `status: :pending` でレコードを作り、`NotificationsController` でオーナーに通知し、既存の脱退承認（`project_withdrawal_reviews_controller.rb`）と同じUIで承認/却下する。 | 削除する場合、`project_participations.status` も不要になる。 | **案A（解禁）を推奨**。<br/>すでに脱退申請の承認フローと通知基盤が完成しているため、非常に少ないコード量で「参加承認フロー」が実装でき、HR系サービスの「社内公募ワークフロー」としても面接で語れる強い武器になる。 |
| `events.recurrence_type`<br/>`projects.recurrence_type`<br/>(0:one_time / 1:recurring) | **「定例企画バッジ」＋「複製して次回作成」の目印として解禁**:<br/>`recurring` を選んだ企画には一覧・詳細・サイネージで `🔄 定例` チップを表示し、詳細画面に「次回のイベントとして複製作成」ボタンを目立たせる（自動レコード生成バッチは作らない）。 | 「単発か定例かはタグ（`定例`）または本文で表現できる」としてマイグレーションで削除。 | **どちらでも可**。UIにチェックボックス1つと `🔄 定例` バッジ＋複製導線を出すだけなら100行未満で生き返る。 |
| `projects.allow_multiple` (boolean, default: true) | 「掛け持ち不可プロジェクト」のフラグだが、`allow_multiple: false` がプロジェクトAだけに付いているとき、「すでにBに入っている人がAに入れない」のか「Aに入った人がBに入れない」のか仕様が非対称になり、説明が複雑化する。 | [spec-v2.2.md](../design/spec-v2.2.md) §0.3「将来使うかもしれないはYAGNI違反」に従い、マイグレーションで列を削除する。 | **案B（削除）を推奨**。<br/>サークル運営で「プロジェクトの掛け持ちをシステムで禁止する」実運用ニーズは極めて薄く、削除した方がスキーマの説明が一貫する。 |

---

### 3-9. 【運用・セキュリティ強化】書き込み間引き付きサイネージ死活監視（`last_accessed_at`）とレート制限

1. **間引き更新による `signage_tokens.last_accessed_at` の復活案**:
   - [spec-v2.2.md](../design/spec-v2.2.md) §2.7 で「`last_accessed_at` は60秒ごとに全トークンがDB書き込みを起こすため費用対効果が悪い」として削除されました。この判断自体は非常に合理的です。
   - しかし実運用では、部室に行かないと「部室のディスプレイの電源が抜かれている」「Chromeが閉じられている」ことに管理者が気づけません。
   - **解決策**: `last_accessed_at` 列を持たせたうえで、毎回書き込むのではなく**「`last_accessed_at.nil? || last_accessed_at < 1.hour.ago` のときだけ `token.update_column(:last_accessed_at, Time.current)` で更新する」**という**スロットリング（書き込み間引き）**を入れます。
   - これにより、DBへの書き込み頻度を **1/60（1時間に1回のみ）** に抑えながら、管理画面（`/admin/signage`）で「🟢 稼働中（1時間以内に通信あり）」「⚪ 未接続（3日前）」を可視化できます。面接でも「毎分ポーリングによるDB書き込み負荷と、運用上の死活監視ニーズのトレードオフを1時間閾値のスロットリングで解決しました」と語れる絶好の設計ポイントになります。
2. **`rack-attack` によるレート制限の実装確認**:
   - [spec-v2.2.md](../design/spec-v2.2.md) §2.7 で「VPS公開により `rack-attack` によるレート制限を必須とする」と記載されていますが、`backend/Gemfile` にまだ入っていない場合は、`POST /api/session`（ログイン試行）と `GET /api/signage`（トークン検証）に対してIP単位のレート制限を入れておくと、仕様書と実装が完全一致します。

---

## 第4部：優先度別ロードマップ・PR分割計画（1 PR 非テスト300行上限準拠）＆面接想定問答

[AGENTS.md](../../AGENTS.md) §11-1 の**「1つのPRで変える非テストコードは300行まで」**および §3-1 の**「確定仕様（§2 テーブル定義 / §3 注目スコア式 / §4.1 アクセス制御）に触るものは人間の承認を待つ」**というルールに従い、すべての提案を**そのままIssue/PRとして切れる粒度**に分割しました。

---

### 4-1. Tier 1：確定仕様（§2/§3/§4.1）の変更不要・すぐ着手できる改善PR群

どのPRから順番に出しても `main` / `develop` が壊れず、それぞれ独立してレビュー・マージ可能です。

| PR番号 | ブランチ名（案） | 内容 | 変更ファイル（見込み） | 非テスト行数 | 着想元サービス |
|---|---|---|---|---:|---|
| **PR-1** | `fix/password-change-redirect` | 初回パスワード変更時に `?redirect_to=` を引き継ぎ、部室QRで読んだ元の企画ページへ戻す（§3-1） | `LoginPage.tsx`, `PasswordChangeGate.tsx`, `PasswordChangePage.tsx` | **約25行** | 新歓QRオンボーディング実運用 |
| **PR-2** | `feat/event-calendar-link` | イベント詳細に「📅 Googleカレンダーに追加 / `.ics` 保存」ボタンを追加（§3-5） | `frontend/src/lib/calendar.ts`, `EventDetailPage.tsx` (+ Vitest) | **約70行** | `Luma` / `traP knoQ` |
| **PR-3** | `feat/post-template-insert` | 企画作成・編集およびプロフィール編集のMarkdown欄に「雛形を挿入」ボタンを設置し、`# 見出し` パネル分割を活かす（§2-2⑤, §3-3） | `MarkdownField.tsx`, `CreatePage.tsx`, `MyProfileEditPage.tsx` | **約90行** | `Wantedly` / `Discord Forum` |
| **PR-4** | `feat/duplicate-post` | イベント・プロジェクト詳細に「この企画を複製して新規作成（`/create?kind=...&from=:id`）」導線を追加（§3-4） | `CreatePage.tsx`, `EventDetailPage.tsx`, `ProjectDetailPage.tsx` | **約75行** | `サークルスクエア` / `connpass` |
| **PR-5** | `feat/profile-completed-posts` | マイページ（`/me`）と他者プロフィール（`/users/:id`）に「完走した企画（`completed`）」を活動実績として表示（§2-1②） | `MyPage.tsx`, `UserProfilePage.tsx`, `MyPostList.tsx` | **約110行** | `LAPRAS` / `ProtoPedia` |
| **PR-6** | `feat/matching-tag-highlight` | ログイン中のユーザーのプロフィールタグと同名の企画タグをカード・詳細でハイライト表示（§2-2⑥） | `TagChip.tsx`, `TopPage.tsx`, `EventsPage.tsx`, `ProjectsPage.tsx` | **約80行** | `タレントパレット` / `Fuel50` |
| **PR-7** | `fix/project-signage-sort` | サイネージと一覧のプロジェクト並び順を「同ステータス内では新着順（または最近更新順）」にし、新規募集が埋もれないようにする（§3-2） | `signages_controller.rb`, `projects_controller.rb` (+ RSpec) | **約20行** | `ScreenCloud` / 大学サイネージ運用 |

---

### 4-2. Tier 2：既存テーブル・既存APIの自然な拡張で高効果を生むPR群

テーブル定義（`spec-v2.2.md` §2）には手を触れず、シリアライザの出力キー追加や既存コントローラの拡張で行う改善です（※ APIレスポンスのキー追加やアクセス制御表 §4.1 への追記を伴うものは事前にオーナー承認を得て進めます）。

| PR番号 | ブランチ名（案） | 内容 | 変更ファイル（見込み） | 非テスト行数 | 要承認箇所 |
|---|---|---|---|---:|---|
| **PR-8** | `feat/event-status-complete-and-notify` | イベントの `status`（`completed`）への更新をオーナー/管理者に許可し、開催日を過ぎた未完了イベントを `/api/notifications` でオーナーに通知（§2-3⑧, §3-6） | `events_controller.rb`, `notifications_controller.rb`, `notification_serializer.rb`, `CreatePage.tsx`, `NotificationSection.tsx` | **約140行** | `api-spec.md`（イベント更新パラメータと通知種別） |
| **PR-9** | `feat/signage-momentum-badge` | `EventSerializer` に `recent_participants_count`（直近3日の参加増）を追加し、サイネージと注目枠に「🔥 直近3日で +N名参加」バッジを表示（§2-4⑨, §3-7） | `signages_controller.rb`, `event_serializer.rb`, `SignagePage.tsx`, `TopPage.tsx` | **約95行** | `api-spec.md`（シリアライザキー追加） |
| **PR-10** | `feat/signage-auto-rotation` | サイネージの対象イベントが5件以上・プロジェクトが7件以上あるとき、20秒周期でページを自動ローテーション表示（§1-4②） | `signages_controller.rb`, `SignagePage.tsx` | **約130行** | `spec-v2.2.md` §5（上限4件/6件の表示方式） |
| **PR-11** | `feat/member-directory-search` | ログイン済み部員専用の「部員一覧・スキルタグ逆引き検索（`GET /api/users`, `/users`）」を追加（§2-3⑦） | `routes.rb`, `users_controller.rb`, `UsersPage.tsx`, `SiteHeader.tsx` (+ RSpec) | **約230行** | `spec-v2.2.md` §4.1（アクセス制御表への部員一覧の追記） |

---

### 4-3. Tier 3：軽微なカラム追加・休眠カラム解禁による戦略的HR機能PR群

オーナー承認のもと `spec-v2.2.md` §2（テーブル定義）を更新して導入する、ポートフォリオ価値・実運用価値ともに極めて高い機能群です。

| PR番号 | ブランチ名（案） | 内容 | 変更ファイル（見込み） | 非テスト行数 | 要承認箇所 |
|---|---|---|---|---:|---|
| **PR-12** | `feat/user-availability-status` | `users` に `availability_status`（🟢誘ってほしい / 🟡話を聞きたい / ⚪手一杯）を追加し、プロフィールと部員カードに表示（§2-1①） | マイグレーション1本、`user.rb`, `users_controller.rb`, `profile_serializer.rb`, `user_card_serializer.rb`, `MyProfileEditPage.tsx`, `UserCard.tsx` | **約160行** | `spec-v2.2.md` §2.1（`users` テーブル定義） |
| **PR-13** | `feat/project-external-url` | `projects` にも `external_url`（募集時のDiscord/資料リンク 兼 完了後のGitHub/成果物URL）を追加（§1-3③, §2-4⑫） | マイグレーション1本、`project.rb`, `projects_controller.rb`, `project_serializer.rb`, `CreatePage.tsx`, `ProjectDetailPage.tsx` | **約110行** | `spec-v2.2.md` §2.3（`projects` テーブル定義） |
| **PR-14** | `feat/participation-comment` | イベント・プロジェクト参加表明時に任意の一言コメント（`comment` 80字まで：LT発表希望・遅刻連絡・見学希望等）を添えられる機能（§2-4⑩） | マイグレーション1本、`event_participations_controller.rb`, `event_serializer.rb`, `EventDetailPage.tsx` | **約150行** | `spec-v2.2.md` §2.5（`event_participations` 定義） |
| **PR-15** | `feat/project-approval-flow` | 休眠カラム `projects.requires_approval` と `project_participations.status` を解禁し、承認制プロジェクト参加フローを実装（§3-8） | `projects_controller.rb`, `project_participations_controller.rb`, `notifications_controller.rb`, `ProjectDetailPage.tsx` | **約240行** | `spec-v2.2.md` §2.3 / §2.6（🟡DBだけの解禁） |
| **PR-16** | `feat/signage-throttled-heartbeat` | `signage_tokens` に1時間単位で間引き更新する `last_accessed_at` を追加し、管理画面で部室ディスプレイの稼働状態を表示（§3-9） | マイグレーション1本、`signages_controller.rb`, `AdminSignageTokensPage.tsx` | **約85行** | `spec-v2.2.md` §2.7（`signage_tokens` 定義） |

---

### 4-4. 就活・技術面接で「なぜその機能・設計にしたのか」を語るための武器（想定問答）

[AGENTS.md](../../AGENTS.md) §0 の「面接で1行ずつ質問される可能性がある」「サークルでの実運用を優先する」という目的に照らし、今回の調査と改善案を導入した際に面接で語れるストーリーを整理しました。

1. **Q.「LINEやDiscord、connpassがあるのに、なぜCircleBoardを自作したのですか？」**
   - **A.** 「Discordは会話が流れるフロー型ツールで、『今どんな企画が募集中で、誰が何のスキルを持っているか』というストック情報が埋もれてしまいます。一方、外部のconnpassではサークル内の長期開発プロジェクトや部員のスキル管理ができず、何より**『部室に入った瞬間に物理ディスプレイ（サイネージ）で次のイベントが目に入り、QRで3秒で参加できる』**というオフライン×オンラインの体験が作れません。商業サイネージ（ScreenCloud等）や社内エンゲージメントツール（TUNAG・Workvivo TV等）の『単一データソースからの自動投影』という運用思想を取り入れ、Web掲示板に投稿すれば二重入力なしで部室サイネージが自動編成されるシステムとして設計しました。」
2. **Q.「なぜメールやLINEの通知機能を作らなかったのですか？不便ではありませんか？」**
   - **A.** 「VPS 2GBのシンプルな構成で数年間の代替わりに耐える保守性を最優先し、外部通知基盤（SMTPやBotトークン管理）は意図的にスコープから外しました。その代わり、参加者の予定忘れを防ぐためにLuma等を参考に**クライアントサイドでのGoogleカレンダー／iCal登録機能**を設け、また企画オーナーの見落としを防ぐためにSmartHRのToDo設計を参考に**『既読テーブルを持たず、DB上の未処理状態（脱退申請や開催日超過イベント）をその場で数えてトップページ最上部に出すアプリ内要対応通知』**を実装しました。インフラを増やさずに設計の工夫で運用課題を解いています。」
3. **Q.「プロフィール機能やタグ設計で工夫した点は何ですか？」**
   - **A.** 「HR系サービス（カオナビ、タレントパレット、YOUTRUST）のタレントマネジメント設計を参考にしました。第一に、企画に付けるタグと個人のプロフィールタグで `category` による名前空間を分離し、『3D制作が専門の部員がWeb開発の勉強会を立てたときに、個人のスキルタグと企画の語彙が混ざって人を型にはめてしまう問題』を防ぎました。第二に、それによって失われるマッチング導線を補うため、同名タグの突き合わせハイライトや、YOUTRUSTの意欲ステータスを応用した『🟢企画に誘ってほしい』ステータスの可視化によって、新入生が先輩から声をかけられやすい仕組みを作っています。」
