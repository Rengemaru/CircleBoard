class Project < ApplicationRecord
  enum :status, { recruiting: 0, in_progress: 1, completed: 2 }
  # 6つのフェーズ(spec-v2.2.md §2.3、docs/features/spec-project-phases-Claude.md §1)。
  # status と同じく recruiting? を作ると名前がぶつかるので、prefix を付けて
  # phase_recruiting? のように呼ぶ
  enum :phase,
       { concept: 0, recruiting: 1, kickoff: 2, planning: 3, executing: 4, done: 5 },
       prefix: true
  enum :recruitment_close_reason, { manual: 0, capacity: 1, kickoff: 2 }, prefix: :recruitment_closed_by
  # 段階6(GitHub 連携)までは circleboard だけを受け付ける。弾くのは API 側で行う
  # validate: true で、知らない値を 500 ではなく 422 にする
  enum :task_location, { circleboard: 0, github: 1 }, prefix: :tasks_on, validate: { allow_nil: true }
  enum :visibility, { active: 0, trashed: 1 }
  # 🟡 DBだけ。UIとロジックは作らない
  enum :recurrence_type, { one_time: 0, recurring: 1 }, prefix: true

  belongs_to :owner, class_name: "User", optional: true

  # 定員判定。capacity が nil のときは無制限(spec-v2.2.md §2.3)。
  # **抜けた人は数えない。** 数えると、脱退したぶんの枠が空かない
  # (2026-09-12 に脱退を足すまではキャンセルの概念が無かった)
  def full?
    capacity.present? && active_project_participations.size >= capacity
  end

  # 今のフェーズを出る(次へ進む)のに足りない項目の名前
  # (spec-project-phases-Claude.md §1)。画面の「次にやること」、要対応、
  # PUT /phase の 422 の missing で同じものを使う。
  #
  # 構想を出るときは、募集フォームの必須(週の時間・連絡手段)もここで求める。
  # 週の時間も連絡手段もない募集は、出しても意味がないため(同 §1)
  def missing_to_advance
    case phase
    when "concept" then blank_attributes(:title, :goal, :ends_on, :weekly_hours, :contact_method)
    when "recruiting" then active_project_participations.empty? ? [ "participants" ] : []
    when "kickoff" then missing_to_leave_kickoff
    when "executing" then blank_attributes(:retrospective)
    else []
    end
  end

  # 募集(spec-project-phases-Claude.md §2)。30日・7日は仮の数字(決定事項 §4.3)。
  # 30日たったら進行役に「まだ募集しますか？」と聞き、そこから7日答えがなければ
  # 募集していないとみなす。列は書き換えない(日次のバッチを足さずに済むように。
  # 理由は spec-v2.2.md §2.3)
  RECRUITMENT_CHECK_AFTER = 30.days
  RECRUITMENT_ANSWER_GRACE = 7.days
  RECRUITMENT_EXPIRES_AFTER = RECRUITMENT_CHECK_AFTER + RECRUITMENT_ANSWER_GRACE

  # 募集を始め直せるフェーズ。構想は下書きで、完了は終わっている
  RECRUITABLE_PHASES = %w[recruiting kickoff planning executing].freeze

  # status の enum が recruiting? を持っているので、名前を分ける
  def recruitment_open?
    recruiting_since.present? && recruiting_since > RECRUITMENT_EXPIRES_AFTER.ago
  end

  # 始める・続ける・追加募集のどれも同じ(30日をここから数え直す)
  def open_recruitment
    self.recruiting_since = Time.current
  end

  # 保存はしない。フェーズの移動など、ほかの変更と一緒に保存するため
  def close_recruitment(reason)
    return if recruiting_since.nil?

    self.recruiting_since = nil
    self.recruitment_closed_at = Time.current
    self.recruitment_close_reason = reason
  end

  # 要対応の「次にやること」に出す項目(spec-project-phases-Claude.md §6)。
  #
  # - 構想・立ち上げは、フォームを埋めれば進めるので、今のフェーズを出るのに足りないもの
  # - 募集の「参加者が1人以上」は進行役が埋められるものではないので出さない
  # - 通ってきたフェーズの必須が空なら、それも出す。今あるプロジェクトを移行すると
  #   空欄が残るため(決定事項 §12.5。求めるのは次にフェーズを進めるとき)
  def next_steps
    current = phase_concept? || phase_kickoff? ? missing_to_advance : []
    (missing_from_earlier_phases + current).uniq
  end

  # フェーズを大まかな状態にまとめる。status の列を消したあとも、管理画面と
  # サイネージ(段階4まで)は「構想・募集中・進行中・終了」の粒度で見せる。
  # 立ち上げ〜実行をまとめるのは、どれも「メンバーが決まって動いている」状態のため
  COARSE_STATUS = {
    "concept" => "concept", "recruiting" => "recruiting", "kickoff" => "in_progress",
    "planning" => "in_progress", "executing" => "in_progress", "done" => "completed"
  }.freeze

  def coarse_status = COARSE_STATUS.fetch(phase)

  def sub_leader_participation
    active_project_participations.find(&:role_sub_leader?)
  end

  # 立ち上げの条件「コアメンバーが自分を含めて2人以上」に使う数。
  # 進行役(参加の行を持たない)を1人として足し、副進行役もコアとして数える
  def core_member_count
    1 + active_project_participations.count { _1.role_core? || _1.role_sub_leader? }
  end

  # presence は DB の NOT NULL 制約に対応させる(spec-v2.2.md §2.3)。
  # capacity は NULL可なので付けない。
  #
  # 長さの上限は NULL可の activity_schedule / meeting_schedule にも付ける。
  # maximum だけの検証は nil も空文字も通すので、必須かどうかとは独立して置ける。
  # 経緯と、DBのカラムに桁数を入れない理由は Event 側に書いてある
  MAX_TITLE_LENGTH = 100
  # Markdown で書けるようにしたぶん増やす(Issue #303、オーナー決定 2026-09-13)。
  # 記法そのものが字数を食う。表を1つ入れると 200〜300字使う
  MAX_DESCRIPTION_LENGTH = 3000
  # 「毎週土曜」「毎週水曜 19:00〜」程度の自由記述。予定表を貼る欄ではない
  MAX_SCHEDULE_LENGTH = 100

  validates :title, presence: true, length: { maximum: MAX_TITLE_LENGTH }
  # 説明は空でもよい(2026-12。spec-v2.2.md §2.3)。必須の「何を作るか」は goal に分けた。
  # 列は NOT NULL のままなので、送られてこなかったときは空文字にする
  attribute :description, :string, default: ""
  validates :description, length: { maximum: MAX_DESCRIPTION_LENGTH }
  validates :activity_schedule, length: { maximum: MAX_SCHEDULE_LENGTH }
  validates :meeting_schedule, length: { maximum: MAX_SCHEDULE_LENGTH }

  # フェーズのフォームの列(2026-12 追加)。どれも NULL可で、必須かどうかは
  # フェーズを動かすときに見る(spec-project-phases-Claude.md §1)。ここは形だけを見る
  MAX_GOAL_LENGTH = 1000
  # 「Discord の #webapp チャンネル」「フロントエンド・未経験OK」程度の1行
  MAX_SHORT_TEXT_LENGTH = 100
  # 振り返り3行。1行100字を目安にする
  MAX_RETROSPECTIVE_LENGTH = 300
  MAX_DELIVERABLE_URL_LENGTH = 2000
  # 週に使う時間の目安。168(1週間の時間)を超える値は入力の誤りなので弾く
  MAX_WEEKLY_HOURS = 168

  validates :goal, length: { maximum: MAX_GOAL_LENGTH }
  validates :contact_method, length: { maximum: MAX_SHORT_TEXT_LENGTH }
  validates :recruiting_roles, length: { maximum: MAX_SHORT_TEXT_LENGTH }
  validates :retrospective, length: { maximum: MAX_RETROSPECTIVE_LENGTH }
  validates :weekly_hours,
            numericality: { only_integer: true, greater_than: 0, less_than_or_equal_to: MAX_WEEKLY_HOURS },
            allow_nil: true
  # Event#external_url と同じ理由で javascript: を弾く
  validates :deliverable_url,
            length: { maximum: MAX_DELIVERABLE_URL_LENGTH },
            format: {
              with: HTTP_URL_SCHEME,
              message: "は http:// または https:// で始めてください",
              allow_blank: true
            }

  # **status から phase を決める。フロントが phase に切り替わるまでの間だけ。**
  # 今の画面と API はまだ status を書くので、phase が取り残されないようにする。
  # status の列を消す PR(spec-project-phases-Claude.md §10 の 11)で一緒に消す
  #
  # **phase を直接入れたときは合わせない。** フェーズを動かす API や構想として作るときは
  # phase が正で、status から決め直すと上書きしてしまう。phase の初期値(0:構想)と
  # 同じ値を入れたときは「変わった」と判定されないので、代入されたかどうかを自分で覚える
  before_validation { self.description = "" if description.nil? }
  before_validation :sync_phase_with_status,
                    if: -> { !@phase_assigned && (new_record? || will_save_change_to_status?) }
  after_save { @phase_assigned = false }

  def phase=(value)
    @phase_assigned = true
    super
  end

  # 定員の範囲(2026-09-12 の監査で追加。オーナー承認済み)。
  #
  # 検証が1つも無く、capacity: -5 が 201 で保存できていた。負の定員は
  # full? が `参加者数 >= -5` で常に true になるので、**誰も参加できない企画**
  # ができる。0 も同じ。
  #
  # 上限を 1000 にしているのは、int4 の限界(2_147_483_647)を超える値を送られると
  # ActiveModel::RangeError が投げられ、422 ではなく 500 になっていたため。
  # サークルの規模から現実的な値で、限界のずっと手前で止める。
  #
  # allow_nil は要る。nil = 無制限が仕様(spec-v2.2.md §2.3)で、
  # numericality は presence と違い nil をそのまま不正として弾く
  MAX_CAPACITY = 1000

  validates :capacity,
            numericality: {
              only_integer: true,
              greater_than: 0,
              less_than_or_equal_to: MAX_CAPACITY
            },
            allow_nil: true

  # その人に見えるプロジェクト(spec-v2.2.md §4.1)。構想(フェーズ0)は進行役の
  # 下書きなので、進行役本人と管理者にしか見えない。ほかの人には「ないもの」として
  # 扱うので、一覧・詳細・参加表明・脱退のどこからでも同じこのスコープを通す
  scope :visible_to, lambda { |user|
    next all if user.admin?

    where.not(phase: :concept).or(where(owner_id: user.id))
  }

  # 募集中(spec-project-phases-Claude.md §2)の SQL 版。数えるときに使う。
  # 判定は recruitment_open? と同じ(37日以内)
  scope :recruitment_open, -> { where("recruiting_since > ?", RECRUITMENT_EXPIRES_AFTER.ago) }

  has_many :project_tags, dependent: :destroy
  has_many :tags, through: :project_tags
  # プロジェクトを消しても参加レコードは残す（project_id が NULL になる）ため
  # dependent は指定しない。DB側の ON DELETE SET NULL に任せる
  has_many :project_participations, dependent: nil
  # 抜けた人を外したもの。数える・並べるのは常にこちらを使う
  # (Event の active_event_participations と同じ形)。
  # 参加した順に並べる。順序を決めないと、役割を変えたときに行の並びが入れ替わる
  has_many :active_project_participations,
           -> { active.order(:id) },
           class_name: "ProjectParticipation",
           inverse_of: :project,
           dependent: nil
  # 要件(spec-v2.2.md §2.9)。消すのは DB の ON DELETE CASCADE に任せる
  has_many :requirements, -> { ordered }, class_name: "ProjectRequirement", inverse_of: :project, dependent: nil

  private

  # 構想(0)を出るときの必須は募集(1)以降、立ち上げ(2)を出るときの必須は計画(3)以降で、
  # すでに満たしているはずのもの
  def missing_from_earlier_phases
    index = Project.phases.fetch(phase)
    missing = []
    missing += blank_attributes(:goal, :ends_on, :weekly_hours, :contact_method) if index >= 1
    missing += missing_to_leave_kickoff if index >= 3
    missing
  end

  def blank_attributes(*names)
    names.select { public_send(_1).blank? }.map(&:to_s)
  end

  # 一覧でも呼ばれるので、読み込み済みの関連から Ruby で数える(N+1 を作らない)
  def missing_to_leave_kickoff
    missing = []
    missing << "sub_leader" if sub_leader_participation.nil?
    missing << "core_members" if core_member_count < 2
    missing << "task_location" if task_location.nil?
    missing << "requirements" if requirements.none? { !_1.shelved? }
    missing
  end

  # 移行のマイグレーションと同じ対応(recruiting → 募集、in_progress → 実行、
  # completed → 完了)。募集に入るときは、募集の30日をここから数える
  PHASE_FOR_STATUS = { "recruiting" => :recruiting, "in_progress" => :executing, "completed" => :done }.freeze

  # phase= を通すと「直接入れた」扱いになるので、属性を直接書く
  def sync_phase_with_status
    self[:phase] = PHASE_FOR_STATUS.fetch(status)
    self.recruiting_since = phase_recruiting? ? (recruiting_since || Time.current) : nil
  end
end
