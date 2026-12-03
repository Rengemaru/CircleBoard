module Api
  # 進行役の引き継ぎ(docs/api-spec.md §3「フェーズと運営の操作」、
  # spec-project-phases-Claude.md §3.1)。本人どうしの合意で行うので、
  # 管理者が代わりに頼んだり受けたりはしない(spec-v2.2.md §4.1)。
  #
  #   POST   … 進行役が副進行役に頼む
  #   PUT    … 副進行役が受ける
  #   DELETE … 進行役が取り消す、または副進行役が断る
  class ProjectOwnerTransfersController < ApplicationController
    include ProjectLeaderActions

    before_action :require_login
    before_action :set_project
    before_action :require_requested, only: [ :update, :destroy ]

    def create
      return render_error(:forbidden, "引き継ぎを頼めるのは進行役だけです") unless owner?
      return render_error(:unprocessable_entity, "先に副進行役を決めてください") if @project.sub_leader_participation.nil?

      @project.update!(owner_transfer_requested_at: Time.current)
      render_project
    end

    def update
      return render_error(:forbidden, "引き継ぎを受けられるのは副進行役だけです") unless sub_leader?

      ProjectOwnerTransfer.new(@project).accept!
      render_project
    end

    def destroy
      return render_error(:forbidden, "取り消せるのは進行役、断れるのは副進行役だけです") unless owner? || sub_leader?

      @project.update!(owner_transfer_requested_at: nil)
      render_project
    end

    private

    def owner? = @project.owner_id == current_user.id
    def sub_leader? = @project.sub_leader_participation&.user_id == current_user.id

    def require_requested
      return if @project.owner_transfer_requested_at.present?

      render_error(:unprocessable_entity, "引き継ぎを頼まれていません")
    end
  end
end
