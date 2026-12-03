module Api
  # PATCH /api/projects/:project_id/participations/:id — 参加者の役割を変える
  # (docs/api-spec.md §3「フェーズと運営の操作」、spec-project-phases-Claude.md §3)。
  #
  # コアの印は進行役・副進行役・管理者が付け外しできる。
  # **副進行役を決める・外すのは進行役と管理者だけ**(spec-v2.2.md §4.1)。
  # 副進行役が自分の席を他人に渡せると、進行役の知らないうちに代わりが変わるため
  class ProjectParticipationRolesController < ApplicationController
    include ProjectLeaderActions

    before_action :require_login
    before_action :set_project
    before_action :require_project_leader_or_admin
    before_action :set_participation

    def update
      role = params.require(:role)
      return render_error(:unprocessable_entity, "知らない役割です") unless ProjectParticipation.roles.key?(role)
      return render_error(:forbidden, "副進行役を決められるのは進行役と管理者だけです") if touches_sub_leader?(role) && !owner_or_admin?(@project)

      @project.transaction do
        # 頼んでいる相手(副進行役)が変わったら、引き継ぎの頼みは取り消す(同 §3.1)
        @project.update!(owner_transfer_requested_at: nil) if @participation.role_sub_leader?
        @participation.update!(role: role)
      end
      render_project
    rescue ActiveRecord::RecordNotUnique
      # 副進行役は1人まで(部分ユニークインデックス)
      render_error(:unprocessable_entity, "副進行役はすでにいます。先に今の副進行役を外してください")
    end

    private

    # 抜けた人の役割は変えない。別のプロジェクトの参加も指せない
    def set_participation
      @participation = @project.active_project_participations.find { _1.id == params[:id].to_i }
      return if @participation

      render_error(:not_found, "参加者が見つかりません")
    end

    def touches_sub_leader?(role)
      role == "sub_leader" || @participation.role_sub_leader?
    end
  end
end
