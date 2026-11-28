# サイネージの見た目 調査メモ（プロジェクト画面）

- **作成日**: 2026-11-29
- **作成者**: Claude
- **目的**: 部室の前を通りすがった人が「思わず足を止めて見たくなる」プロジェクト画面を作るため、いろいろなサイネージの見た目と、人が画面を見る・見ない理由を調べた

---

## 1. 調べ方

「調べる → 実際に見る」を3周した。4周目の検索で出てきたのは、すでに見つけた型の言い換えか、部室では使えない型（曲面ディスプレイ向けの立体映像など）だけだったので、ここで出尽くしたと判断した。

| 周 | 調べたこと | 実際に見たもの（Chrome で画面を確認） |
|---|---|---|
| 1 | 人が公共の画面を無視する理由、サイネージの作法、パタパタ式の表示板、オフィスのテレビ用ダッシュボード、ゲームの待機画面、e スポーツの放送画面 | Dribbble「digital signage」「tv dashboard」「departure board」「kinetic typography poster」 |
| 2 | 目立たない表示（calm technology）、人が集まると人が集まる効果、バス停の LED 表示、美術館のロビー画面、Spotify Wrapped の見せ方 | Dribbble「quest board game ui」「bento grid dashboard」「stadium scoreboard」 |
| 3 | 路線図、ドット表示、スイス風のポスター、ドット絵のゲーム画面 | Dribbble「metro map infographic」「flip dot」「swiss grid poster」「pixel art ui retro game」 |
| 4（確認） | 2026年のサイネージの傾向、パタパタ式の表示板の効果 | ― |

---

## 2. 分かったこと（要点）

1. **人が画面を無視する一番の理由は「どうせつまらない（広告だ）」という予想**。画面を見る人は通行人の6〜16%ほどで、見る時間も1〜2秒しかない（display blindness）
2. **待っている場所では見られ、急いでいる場所では見られない**。部室の前は「通りがかり」なので、**1〜2秒で1つのことが伝わる**作りにする必要がある
3. **動きは目を引くが、出しすぎると内容を邪魔する**。一定の間隔で「変わる瞬間」を作り、ずっと動かし続けない方がよい
4. **いつも同じ画面は、すぐ壁紙になる**。毎日少しずつ違う、今日は昨日と違う、が効く（新しさの効果は数週間〜数か月で薄れるが、中身が変われば戻る）
5. **人が見ていると、人が寄ってくる**。誰かが QR を読んでいる姿そのものが、次の人を呼ぶ

---

## 3. 目を引く型の一覧

| # | 型 | どこで見たか | なぜ目を引くか | CircleBoard に合うか |
|---|---|---|---|---|
| 1 | **パタパタ式の表示板**（文字が回って切り替わる） | Dribbble「departure board」、Vestaboard、Split-Flap（GitHub） | 文字が回る「瞬間」に目が向く。駅や空港の記憶で「何かの案内だ」と分かる | ◎ 一覧を表で見せられる。切り替わりの瞬間を作れる |
| 2 | **ドットの LED 表示**（バス停・電光掲示板） | Kontrapunkt の「Dot Via 16」、バス停の表示の研究 | 光るドットは遠くからでも読みやすく、生活の中で「見る習慣」がある | ◎ CircleBoard のきっかけになったバスのサイネージと同じ系統 |
| 3 | **大きな文字で1つだけ見せるポスター**（スイス風・動く文字） | Dribbble「kinetic typography poster」「swiss grid poster」 | 画面いっぱいの文字と強い色は、1秒で目に入る。広告に見えない | ◎ 1件ずつ切り替えれば、通りがかりの1〜2秒で1つ伝わる |
| 4 | **ストーリー形式**（上に進み具合の線、1枚ずつ進む） | Spotify Wrapped（Instagram のストーリー形式） | 今どこまで進んだか、あと何枚かが分かるので、最後まで見たくなる | ○ ポスター型と組み合わせる |
| 5 | **ゲームの待機画面とクエスト掲示板** | アーケードの待機画面（attract mode）、Dribbble「pixel art ui」「quest board」 | 点滅する「INSERT COIN」のような呼びかけ。「パーティ募集」は参加を誘う言葉として強い | ◎ 「募集中」と「仲間を集める」が、そのままゲームの言葉になる |
| 6 | **路線図** | Dribbble「metro map」 | 線と駅で「今どこにいるか」が一目で分かる。駅名は大きく少ない | ◎ フェーズ（募集→準備→進行→完成）を駅にできる。工程名を文字で出さずに位置を見せられる |
| 7 | **大小のタイルを組み合わせる画面**（ベントーグリッド） | Dribbble「bento grid dashboard」 | 大きいタイルが主役、小さいタイルが脇役と、見る順番が自然に決まる。輪の形の進み具合は遠くから読める | ○ 主役を入れ替えることで動きを作れる |
| 8 | **ニュース番組の画面**（速報、テロップ、下に流れる文字） | e スポーツ・スポーツ放送の画面（lower third、ticker） | 「速報」は反射的に見てしまう。下に流れる文字は、目の端で動き続ける | ○ 完成を「速報」として見せられる |
| 9 | **スコアボード** | Dribbble「stadium scoreboard」 | 光る数字と色分けで、遠くから状態が分かる | △ 順位を付ける見た目は、比べ合いにつながるので避ける |
| 10 | **ゆっくり動く背景・生成される絵**（目立たない表示） | calm technology、Terrell Place のロビー画面、美術館のロビー画面 | 毎日少しずつ違う絵になる。急かさず、目の端に入る | ○ 焼き付き対策にもなる。主張が弱いので、主役を前に出す仕掛けと組み合わせる |
| 11 | **人が見ている姿で人が寄る** | 人が集まると人が集まる効果（honeypot effect）の研究 | 誰かが見ていると、何を見ているか気になる | ○ 画面の外の話。QR の前に人が立ちやすい作りにする |
| 12 | **業務用テンプレート**（メニュー、売り場） | Dribbble「digital signage」 | 情報量は多いが、通りがかりには読めない | ✕ 目指す方向ではない（「広告っぽい」と思われて無視される） |

---

## 4. CircleBoard の画面に共通して入れたこと

- **QR の周りに「残り時間の輪」**：ローテーションしても、近づいた人が「あと何秒この画面か」が分かる。輪が一周したら次へ切り替わる
- **切り替わりの瞬間を作り、それ以外は静かにする**：ずっと動かし続けない
- **焼き付き対策**：60秒ごとに画面全体を数 px ずらす。ゆっくり動く案は、それ自体が対策になる
- **出さないもの**：工程名、タスクの個数、詰まっている・遅れている・止まっている、個人名
- **並び順**：募集中 → メンバー募集 → 準備中 → 進行中（最近動いた順） → 完成！

---

## 5. 出典

### 人が画面を見る・見ない理由
- [Müller et al. (2009) Display Blindness](https://doi.org/10.1007/978-3-642-01516-8_1)
- [Memarovic et al. (2015) Understanding Display Blindness（PerDis）](https://www.medien.ifi.lmu.de/pubdb/publications/pub/memarovic2015perdis/memarovic2015perdis.pdf)
- [Dalton et al. Eye-tracking study of public displays（UCL）](https://discovery-pp.ucl.ac.uk/id/eprint/1488204/1/Marshall_pn236-dalton.pdf)
- [Uncovering How People Approach Interactive Installations（honeypot effect, KU Leuven）](https://rxd.architectuur.kuleuven.be/research/thehoneypoteffect/)
- [Müller et al. (2012) Shop window field study（CHI）](https://www.medien.ifi.lmu.de/pubdb/publications/pub/mueller2012chi/mueller2012chi.pdf)
- [Calm technology（Wikipedia）](https://en.wikipedia.org/wiki/Calm_technology)
- [Creating Peripheral Displays（CMU）](https://www.hcii.cmu.edu/project/creating-peripheral-displays)

### サイネージの作法
- [University of Michigan: Content Best Practices](https://its.umich.edu/communication/television-video/digital-signage/content-best-practices)
- [Yodeck: Digital signage design](https://www.yodeck.com/use-cases/digital-signage-design/)
- [CrownTV: Digital signage design](https://www.crowntv-us.com/blog/digital-signage-design/)
- [Klipfolio: Best practices for large-screen wallboards](https://www.klipfolio.com/articles/best-practices-large-screen-wallboard-tv-dashboard)
- [Rise Vision: TV dashboards](https://risevision.com/tv-dashboards)

### 型ごとの参照
- [Split-flap display（Wikipedia）](https://en.wikipedia.org/wiki/Split-flap_display)、[baspete/Split-Flap（GitHub）](https://www.github.com/baspete/Split-Flap)、[Vestaboard](https://www.vestaboard.com/split-flap-display)
- [Kontrapunkt: Dots for timeless typography（DSB の LED 表示）](https://kontrapunkt.com/journal/dots-for-timeless-typography-dsb-display-train)
- [UK report on bus information display design](https://core.ac.uk/download/288387333.pdf)
- [Attract Mode（TV Tropes）](https://tvtropes.org/pmwiki/pmwiki.php/Main/AttractMode)、[Handsome Meat: Creating an Attract Mode for NES Games](https://www.gamedeveloper.com/programming/handsome-meat-creating-an-attract-mode-for-nes-games)
- [School of Motion: Sports lower thirds](https://schoolofmotion.com/blog/sports-lower-thirds)、[Unreal Engine: Rocket League Hype Chamber](https://www.unrealengine.com/spotlights/enter-the-rocket-league-hype-chamber-a-new-sample-for-broadcast-and-live-events)
- [It's Nice That: Spotify Wrapped 2024](https://www.itsnicethat.com/features/spotify-wrapped-2024-graphic-design-041224)
- [Bluecadet: Cleveland Museum of Art lobby](https://www.bluecadet.com/work/cleveland-museum-of-art)、[Gensler: Creating meaningful content for the built environment](https://www.gensler.com/blog/creating-meaningful-content-for-the-built-environment)
- [BrightSign: 2026 trends in digital signage](https://brightsign.biz/blog/five-digital-signage-trends-to-watch-in-2026)
- Dribbble の検索結果（digital signage / tv dashboard / departure board / kinetic typography poster / quest board game ui / bento grid dashboard / stadium scoreboard / metro map infographic / flip dot / swiss grid poster / pixel art ui retro game）
