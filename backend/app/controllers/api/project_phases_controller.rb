module Api
  # PUT /api/projects/:project_id/phase — フェーズを1つ進める・1つ戻す
  # (docs/api-spec.md §3「フェーズと運営の操作」)。
  #
  # 動かすのは進行役・副進行役・管理者だけ。フェーズごとの条件と
  # 一緒に起きることは ProjectPhaseTransition に置く
  class ProjectPhasesController < ApplicationController
    include ProjectLeaderActions

    before_action :require_login
    before_action :set_project
    before_action :require_project_leader_or_admin

    def update
      transition = ProjectPhaseTransition.new(@project, to: params.require(:phase))

      if transition.call
        render_project
      else
        render_error(:unprocessable_entity, transition.error, missing: transition.missing)
      end
    end
  end
end
