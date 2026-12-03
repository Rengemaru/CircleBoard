module Api
  # 募集を始める・続ける・閉じる(docs/api-spec.md §3「フェーズと運営の操作」、
  # docs/features/spec-project-phases-Claude.md §2)。
  #
  #   POST   /api/projects/:project_id/recruitment … 始める。追加募集も「続ける」もこれ
  #   DELETE /api/projects/:project_id/recruitment … 閉じる
  class ProjectRecruitmentsController < ApplicationController
    include ProjectLeaderActions

    before_action :require_login
    before_action :set_project
    before_action :require_project_leader_or_admin

    def create
      unless Project::RECRUITABLE_PHASES.include?(@project.phase)
        return render_error(:unprocessable_entity, "構想と完了のプロジェクトでは募集できません")
      end

      @project.open_recruitment
      @project.save!
      render_project
    end

    def destroy
      return render_error(:unprocessable_entity, "募集していません") unless @project.recruitment_open?

      @project.close_recruitment(:manual)
      @project.save!
      render_project
    end
  end
end
