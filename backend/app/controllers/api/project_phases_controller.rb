module Api
  # PUT /api/projects/:project_id/phase — フェーズを1つ進める・1つ戻す
  # (docs/api-spec.md §3「フェーズと運営の操作」)。
  #
  # 動かすのは進行役・副進行役・管理者だけ。フェーズごとの条件と
  # 一緒に起きることは ProjectPhaseTransition に置く
  class ProjectPhasesController < ApplicationController
    before_action :require_login
    before_action :set_project
    before_action :require_project_leader_or_admin

    def update
      transition = ProjectPhaseTransition.new(@project, to: params.require(:phase))

      if transition.call
        render json: ProjectSerializer.new(reloaded_project, current_user: current_user).as_json
      else
        render_error(:unprocessable_entity, transition.error, missing: transition.missing)
      end
    end

    private

    # 構想はほかの人には「ないもの」なので、ここでも visible_to を通す
    def set_project
      @project = Project.active.visible_to(current_user)
                        .includes(active_project_participations: :user)
                        .find_by(id: params[:project_id])
      return if @project

      render_error(:not_found, "プロジェクトが見つかりません")
    end

    def require_project_leader_or_admin
      return if project_leader_or_admin?(@project)

      render_error(:forbidden, "フェーズを動かせるのは進行役・副進行役・管理者だけです")
    end

    # includes はN+1対策(AGENTS.md §3-3)。詳細と同じものを引き直して返す
    def reloaded_project
      Project.includes(:tags, :owner, active_project_participations: :user).find(@project.id)
    end
  end
end
