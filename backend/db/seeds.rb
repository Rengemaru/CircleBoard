# 開発用のシードデータ。
#
# 何度実行しても壊れないよう find_or_create_by! で書く。2回目以降は
# ブロックが実行されないため、レコードは増えない。
#
# 開発環境専用。パスワードは全員 password123（README に明記）。
#
# テストDBには入れない。db:prepare は DB を新しく作ったときに seed も流すので、
# CI のテストDBに開発用データが混ざる。件数やIDを数える spec が落ちるうえ、
# 同名タグの一意制約にも当たる（実際に 270 件中 92 件が落ちた）。
if Rails.env.test?
  puts "test 環境では seed を流さない"
  return
end

puts "== users =="
admin, taro, hanako, ichiro = [
  { email: "admin@example.ac.jp",  name: "部長 管理", role: :admin,  enrollment_year: 2024, graduation_year: 2028 },
  { email: "taro@example.ac.jp",   name: "山田太郎",  role: :member, enrollment_year: 2026, graduation_year: 2030 },
  { email: "hanako@example.ac.jp", name: "佐藤花子",  role: :member, enrollment_year: 2025, graduation_year: 2029 },
  { email: "ichiro@example.ac.jp", name: "鈴木一郎",  role: :member, enrollment_year: 2024, graduation_year: 2028 }
].map do |attrs|
  user = User.find_or_create_by!(email: attrs[:email]) do |u|
    u.name = attrs[:name]
    u.enrollment_year = attrs[:enrollment_year]
    u.graduation_year = attrs[:graduation_year]
  end
  # 2回目以降も、ログインできる状態に戻す。画面からパスワードや権限を変えたり
  # 停止したりして動作確認すると、そのアカウントで二度と入れなくなる
  # (実際に admin のパスワードが変わっていて、管理画面を確かめられなかった)。
  # イベントの開催日時と同じく「もう一度 db:seed を流せば直る」状態にしておく
  user.update!(role: attrs[:role], password: "password123", suspended_at: nil)
  user
end
puts "users: #{User.count}"

puts "== tags =="
TAG_NAMES = [ "Web開発", "ゲーム制作", "機械学習", "ハッカソン", "LT", "競プロ", "交流", "新入生", "初心者歓迎" ].freeze
tags = TAG_NAMES.index_with do |name|
  Tag.find_or_create_by!(name: name) { |t| t.category = :project_event }
end
puts "tags: #{Tag.count}"

puts "== events =="
# starts_at は注目スコア(§3)の動作確認に使うため、意図的に散らしている。
#   3日後  … 開催間近ボーナスが大きく効く
#   8日後  … 中間
#   20日後 … 14日を超えるのでボーナスは0
#   過去   … 表示対象から除外される
events = [
  {
    title: "新歓ハッカソン2026", starts_at: 3.days.from_now, capacity: 20, owner: hanako,
    location: "部室A", tags: [ "ハッカソン", "新入生", "初心者歓迎" ],
    description: "初心者大歓迎！2日間でチーム開発を体験します。"
  },
  {
    title: "LT大会 vol.13", starts_at: 8.days.from_now, capacity: 30, owner: taro,
    location: "情報棟202", tags: [ "LT", "交流" ],
    description: "5分間で好きなことを話す会。テーマ自由。"
  },
  {
    title: "競プロ勉強会", starts_at: 20.days.from_now, capacity: nil, owner: ichiro,
    location: "オンライン", tags: [ "競プロ", "初心者歓迎" ],
    description: "ABC埋めをもくもくやります。人数制限なし。"
  },
  {
    title: "春の新入生歓迎会", starts_at: 10.days.ago, capacity: 40, owner: admin,
    location: "学生会館ホール", tags: [ "新入生", "交流" ],
    description: "終了したイベント。過去分の表示確認用。"
  }
].map do |attrs|
  event = Event.find_or_create_by!(title: attrs[:title]) do |e|
    e.description = attrs[:description]
    e.location = attrs[:location]
    e.capacity = attrs[:capacity]
    e.owner = attrs[:owner]
    # starts_at は NOT NULL。ここで入れないと作成時のバリデーションで落ちる
    e.starts_at = attrs[:starts_at]
    e.status = attrs[:starts_at].past? ? :completed : :recruiting
  end
  # 2回目以降はブロックが実行されないので、開催日時はここで入れ直す。
  # 入れ直さないと、seed を流した日から時間が経つうちに4件とも過去日付になり、
  # 注目枠・サイネージ・ピン留めの候補が全部空になる。
  # 「もう一度 db:seed を流せば直る」状態にしておく
  event.update!(
    starts_at: attrs[:starts_at],
    status: attrs[:starts_at].past? ? :completed : :recruiting
  )
  event.tags = attrs[:tags].map { |name| tags[name] }
  event
end
hackathon, lt, kyopro, welcome = events
puts "events: #{Event.count}"

puts "== projects =="
# フェーズと、募集に出すときに要る項目(spec-project-phases-Claude.md §1)。
# 構想(下書き)は、画面から作って確かめる
ready = { goal: "部内で使うものを作る", ends_on: Date.current + 120, weekly_hours: 3, contact_method: "Discord" }
[
  {
    title: "Webアプリ開発チーム", phase: :recruiting, capacity: 6, owner: hanako,
    activity_schedule: "毎週土曜", meeting_schedule: "毎週水曜 19:00〜",
    tags: [ "Web開発" ], description: "部内で使うツールを作っています。"
  },
  {
    title: "自作ゲーム制作", phase: :recruiting, capacity: 4, owner: taro,
    activity_schedule: "隔週日曜", meeting_schedule: "毎週金曜 18:00〜",
    tags: [ "ゲーム制作" ], description: "Unityで2Dアクションを作ります。"
  },
  {
    title: "機械学習輪読会", phase: :executing, capacity: nil, owner: ichiro,
    activity_schedule: "毎週火曜", meeting_schedule: "毎週火曜 20:00〜",
    tags: [ "機械学習" ], description: "実行中です。"
  }
].each do |attrs|
  project = Project.find_or_create_by!(title: attrs[:title]) do |p|
    p.description = attrs[:description]
    p.activity_schedule = attrs[:activity_schedule]
    p.meeting_schedule = attrs[:meeting_schedule]
    p.capacity = attrs[:capacity]
    p.phase = attrs[:phase]
    # 募集中なら募集の30日をここから数える
    p.recruiting_since = Time.current if attrs[:phase] == :recruiting
    p.assign_attributes(ready)
    p.owner = attrs[:owner]
  end
  project.tags = attrs[:tags].map { |name| tags[name] }
end
puts "projects: #{Project.count}"

puts "== event_participations =="
# 同一(event, user)の組は1つだけ作る。部分ユニークインデックス
# index_event_participations_active は cancelled_at IS NULL の行のみを
# 対象とするため、参加中の行を2つ作ると衝突する。
[
  { event: hackathon, user: taro,   cancelled_at: nil },
  { event: hackathon, user: ichiro, cancelled_at: nil },
  { event: hackathon, user: admin,  cancelled_at: 2.days.ago },
  { event: lt,        user: hanako, cancelled_at: nil },
  { event: lt,        user: ichiro, cancelled_at: 1.day.ago },
  { event: kyopro,    user: taro,   cancelled_at: nil },
  { event: welcome,   user: hanako, cancelled_at: nil }
].each do |attrs|
  EventParticipation.find_or_create_by!(event: attrs[:event], user: attrs[:user]) do |p|
    p.cancelled_at = attrs[:cancelled_at]
  end
end
puts "event_participations: #{EventParticipation.count}（うちキャンセル済み #{EventParticipation.where.not(cancelled_at: nil).count}）"

puts "== project_participations =="
web_app = Project.find_by!(title: "Webアプリ開発チーム")
ml = Project.find_by!(title: "機械学習輪読会")
[
  { project: web_app, user: taro },
  { project: web_app, user: ichiro },
  { project: ml,      user: hanako }
].each do |attrs|
  ProjectParticipation.find_or_create_by!(project: attrs[:project], user: attrs[:user])
end
puts "project_participations: #{ProjectParticipation.count}"

puts "== signage_tokens =="
# token は再実行で作り直さない。既存の端末に配ったURLが無効になるため。
SignageToken.find_or_create_by!(name: "部室メインディスプレイ") do |t|
  t.token = SecureRandom.hex(16)
end
puts "signage_tokens: #{SignageToken.count}"

puts "seed 完了"
