# プロジェクトの運営で、その人が対応すべきこと(要対応)。
# 段階1で足す4種類(docs/features/spec-project-phases-Claude.md §6、docs/api-spec.md §5.5)。
#
# 今の通知と同じく既読は持たず、今の状態から数える。対応すれば条件から外れて消える。
# 並べ方の3段階と「上に上げる仕組み」は段階5で作るので、ここでは種類ごとにまとめて返す。
#
# **宛先の本人にだけ返す。** 管理者に全件を返すのは脱退申請だけ(api-spec.md §5.5)
class ProjectActionItems
  # 構想〜実行。完了したプロジェクトに対応すべきことはない
  OPEN_PHASES = %w[concept recruiting kickoff planning executing].freeze
  # 終わる日を過ぎたかを見るフェーズ。構想は下書きで、まだ始まっていない
  RUNNING_PHASES = %w[recruiting kickoff planning executing].freeze

  def initialize(user)
    @user = user
  end

  def items
    owner_transfer_items + owned_project_items
  end

  private

  def owned_project_items
    owned_projects.flat_map do |project|
      [ recruitment_check_item(project), end_date_passed_item(project), next_step_item(project) ].compact
    end
  end

  # includes はN+1対策(AGENTS.md §3-3)。次にやることの判定で参加者を数える
  def owned_projects
    Project.active.where(owner: @user, phase: OPEN_PHASES)
           .includes(:active_project_participations, :requirements)
           .order(:id)
  end

  def recruitment_check_item(project)
    return unless project.recruitment_open?
    return if project.recruiting_since > Project::RECRUITMENT_CHECK_AFTER.ago

    { type: "project_recruitment_check", project: project_json(project),
      recruiting_since: project.recruiting_since.iso8601 }
  end

  def end_date_passed_item(project)
    return unless RUNNING_PHASES.include?(project.phase)
    return if project.ends_on.nil? || project.ends_on >= Date.current

    { type: "project_end_date_passed", project: project_json(project), ends_on: project.ends_on.iso8601 }
  end

  def next_step_item(project)
    missing = project.next_steps
    return if missing.empty?

    { type: "project_next_step", project: project_json(project), phase: project.phase, missing: missing }
  end

  # 自分が副進行役で、進行役から引き継ぎを頼まれているもの
  def owner_transfer_items
    Project.active.where.not(owner_transfer_requested_at: nil)
           .joins(:active_project_participations)
           .where(project_participations: { user_id: @user.id, role: :sub_leader })
           .includes(:owner)
           .order(:owner_transfer_requested_at)
           .map do |project|
      { type: "project_owner_transfer", project: project_json(project),
        requested_at: project.owner_transfer_requested_at.iso8601,
        owner: project.owner && UserCardSerializer.new(project.owner).as_json }
    end
  end

  def project_json(project)
    { id: project.id, title: project.title }
  end
end
