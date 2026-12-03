module Api
  # 要件を足す・直す(docs/api-spec.md §3「フェーズと運営の操作」、
  # spec-project-phases-Claude.md §4)。
  #
  #   POST  /api/projects/:project_id/requirements     … 参加中のメンバーなら誰でも足せる
  #   PATCH /api/projects/:project_id/requirements/:id … 直す・見送り・並べ替えは進行役・副進行役・管理者
  class ProjectRequirementsController < ApplicationController
    include ProjectLeaderActions

    before_action :require_login
    before_action :set_project
    before_action :require_member_or_leader, only: [ :create ]
    before_action :require_project_leader_or_admin, only: [ :update ]
    before_action :set_requirement, only: [ :update ]

    def create
      requirement = @project.requirements.new(create_params.merge(created_by: current_user, position: next_position))

      if requirement.save
        render json: ProjectRequirementSerializer.new(requirement).as_json, status: :created
      else
        render_error(:unprocessable_entity, requirement.errors.full_messages.join("、"))
      end
    end

    def update
      @requirement.assign_attributes(update_params)
      apply_shelved(shelved_param) unless shelved_param.nil?

      if @requirement.save
        render_project
      else
        render_error(:unprocessable_entity, @requirement.errors.full_messages.join("、"))
      end
    end

    private

    def require_member_or_leader
      return if project_leader_or_admin?(@project)
      return if @project.active_project_participations.any? { _1.user_id == current_user.id }

      render_error(:forbidden, "要件を足せるのは、このプロジェクトに参加している人だけです")
    end

    def set_requirement
      @requirement = @project.requirements.find { _1.id == params[:id].to_i }
      return if @requirement

      render_error(:not_found, "要件が見つかりません")
    end

    def next_position
      (@project.requirements.map(&:position).max || -1) + 1
    end

    def create_params
      params.permit(:body, :priority)
    end

    def update_params
      params.permit(:body, :priority, :position)
    end

    # 見送りは真偽値で受け取り、時刻で持つ(spec-v2.2.md §2.9)。
    # すでに見送りのものをもう一度見送りにしても、最初の時刻を残す
    def apply_shelved(shelved)
      @requirement.shelved_at = shelved ? (@requirement.shelved_at || Time.current) : nil
    end

    def shelved_param
      return nil unless params.key?(:shelved)

      ActiveModel::Type::Boolean.new.cast(params[:shelved])
    end
  end
end
