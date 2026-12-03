module Api
  class ProjectParticipationsController < ApplicationController
    before_action :require_login
    before_action :set_project

    # POST /api/projects/:project_id/participation
    #
    # 即時に参加になる。承認制は作らない(spec-v2.2.md §2.6、決定事項 §12.5)。
    def create
      # **owner は参加表明できない。** 脱退の方は owner を弾いているので
      # (project_withdrawals_controller.rb)、参加だけ通ると
      # 「参加はできるが抜けられない」状態を自分で作れてしまう(Issue #307)
      if @project.owner_id == current_user.id
        return render_error(:unprocessable_entity, "主催者は参加表明できません")
      end

      return render_error(:unprocessable_entity, "すでに参加しています") if already_joined?
      # 参加は募集中(追加募集を含む)だけ受け付ける(spec-project-phases-Claude.md §2)
      return render_error(:unprocessable_entity, "このプロジェクトは今は募集していません") unless @project.recruitment_open?
      return render_error(:unprocessable_entity, "定員に達しています") if @project.full?

      @project.transaction do
        @project.project_participations.create!(user: current_user)
        close_recruitment_if_full
      end
      render json: project_json, status: :created
    rescue ActiveRecord::RecordNotUnique
      # UNIQUE(project_id, user_id) が最後の砦。同時に2回押されても二重にならない
      render_error(:unprocessable_entity, "すでに参加しています")
    end

    private

    # この参加で定員に達したら募集を閉じる(決定事項 §4.3)。
    # 関連はキャッシュ済みなので、数え直すために読み直す
    def close_recruitment_if_full
      @project.active_project_participations.reset
      return unless @project.full?

      @project.close_recruitment(:capacity)
      @project.save!
    end

    def set_project
      @project = Project.active.visible_to(current_user).find_by(id: params[:project_id])
      return if @project

      render_error(:not_found, "プロジェクトが見つかりません")
    end

    # 抜けた人は「参加していない」。もう一度参加できる
    # (部分ユニークインデックスも同じ条件で貼ってある)
    def already_joined?
      @project.active_project_participations.exists?(user: current_user)
    end

    def project_json
      project = Project.active
                       .includes(:tags, :owner, :requirements, active_project_participations: :user)
                       .find(@project.id)
      ProjectSerializer.new(project, current_user: current_user).as_json
    end
  end
end
