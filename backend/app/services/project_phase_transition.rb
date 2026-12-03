# プロジェクトのフェーズを1つ進める・1つ戻す(docs/features/spec-project-phases-Claude.md §1.1)。
#
# コントローラに置かないのは、フェーズごとの「一緒に起きること」が増えていくため
# (AGENTS.md §4「分岐が増えたらモデルかサービスクラスへ」)。段階2以降で
# MCP からも同じ動きを呼ぶ予定がある(決定事項 §11.3 の change_phase)。
#
#   transition = ProjectPhaseTransition.new(project, to: "kickoff")
#   transition.call      # => true / false
#   transition.missing   # => ["sub_leader", ...](進めるのに足りないもの)
#   transition.error     # => 画面に出す一文
class ProjectPhaseTransition
  PHASES = Project.phases.keys.freeze

  # status の列を消すまでは、今の画面と API が読む status も合わせる
  # (spec-project-phases-Claude.md §10 の 11 で一緒に消す)
  STATUS_FOR_PHASE = {
    "concept" => "recruiting", "recruiting" => "recruiting", "kickoff" => "in_progress",
    "planning" => "in_progress", "executing" => "in_progress", "done" => "completed"
  }.freeze

  attr_reader :missing, :error

  def initialize(project, to:)
    @project = project
    @to = to.to_s
    @missing = []
    @error = nil
  end

  def call
    return reject("知らないフェーズです") unless PHASES.include?(@to)
    return reject("フェーズは1つずつしか動かせません") unless adjacent?

    if forward?
      @missing = @project.missing_to_advance
      return reject("次のフェーズに進むには、足りない項目があります") if @missing.any?
    end

    @project.transaction do
      apply_side_effects
      @project.phase = @to
      @project.status = STATUS_FOR_PHASE.fetch(@to)
      @project.save!
    end
    true
  end

  private

  def from_index = PHASES.index(@project.phase)
  def to_index = PHASES.index(@to)
  def forward? = to_index == from_index + 1
  def adjacent? = (to_index - from_index).abs == 1

  def reject(message)
    @error = message
    false
  end

  # 戻すときは条件を見ない。足りなくなったものは要対応の「次にやること」に出す
  # (決定事項 §4.2)。表は spec-project-phases-Claude.md §1.1
  def apply_side_effects
    case [ @project.phase, @to ]
    in [ "concept", "recruiting" ]
      @project.recruiting_since = Time.current
    in [ "recruiting", "kickoff" ]
      close_recruitment(:kickoff)
    in [ "recruiting", "concept" ]
      close_recruitment(:manual)
    in [ "executing", "done" ]
      close_recruitment(:manual)
      @project.completed_at = Time.current
    in [ "done", "executing" ]
      @project.completed_at = nil
    else
      nil
    end
  end

  def close_recruitment(reason)
    return if @project.recruiting_since.nil?

    @project.recruiting_since = nil
    @project.recruitment_closed_at = Time.current
    @project.recruitment_close_reason = reason
  end
end
