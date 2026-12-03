# 進行役・副進行役・管理者がプロジェクトを運営する操作の共通部分
# (フェーズ、募集、役割、引き継ぎ、要件など。docs/api-spec.md §3「フェーズと運営の操作」)。
#
# どの操作も「プロジェクトを探す → 運営してよい人か確かめる → 更新後の詳細を返す」
# の形なので、そこだけをまとめる。権限の判定は ApplicationController にある
module ProjectLeaderActions
  extend ActiveSupport::Concern

  private

  # 構想はほかの人には「ないもの」なので、visible_to を通して 404 にする(spec-v2.2.md §4.1)
  def set_project
    @project = Project.active.visible_to(current_user)
                      .includes(:requirements, active_project_participations: :user)
                      .find_by(id: params[:project_id])
    return if @project

    render_error(:not_found, "プロジェクトが見つかりません")
  end

  def require_project_leader_or_admin
    return if project_leader_or_admin?(@project)

    render_error(:forbidden, "この操作ができるのは進行役・副進行役・管理者だけです")
  end

  # 成功したら更新後の詳細を返し、画面がそのまま描き直せるようにする。
  # includes はN+1対策(AGENTS.md §3-3)
  # 複製のように別のプロジェクトを返すときは project と status を渡す
  def render_project(project = @project, status: :ok)
    project = Project.includes(:tags, :owner, :requirements, active_project_participations: :user).find(project.id)
    render json: ProjectSerializer.new(project, current_user: current_user).as_json, status: status
  end
end
