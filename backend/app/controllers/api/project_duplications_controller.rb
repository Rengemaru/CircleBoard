module Api
  # POST /api/projects/:project_id/duplication — 複製して次のシーズンを作る
  # (docs/api-spec.md §3「フェーズと運営の操作」、spec-project-phases-Claude.md §5)。
  # どのフェーズからでも押せる。新しいプロジェクトは構想で、押した人が進行役になる
  class ProjectDuplicationsController < ApplicationController
    include ProjectLeaderActions

    before_action :require_login
    before_action :set_project
    before_action :require_project_leader_or_admin

    def create
      copy = ProjectDuplication.new(@project, owner: current_user).call
      render_project(copy, status: :created)
    end
  end
end
