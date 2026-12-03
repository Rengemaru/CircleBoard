# 副進行役が進行役の引き継ぎを受ける(docs/features/spec-project-phases-Claude.md §3.1)。
#
# 進行役は参加の行を持たない(owner は参加表明できない。Issue #307)ので、
# 引き継ぎは3つの行を同時に動かす。途中で止まると「進行役が2人」や
# 「副進行役の席が二重」になるので、1つのトランザクションで行う。
#
#   1. 副進行役だった人の参加の行を閉じる(進行役になるので参加の行は要らない)
#   2. owner_id をその人にし、頼みを消す
#   3. 元の進行役の参加の行を作り、副進行役にする(役割を入れ替える)
#
# 1 を先にするのは、副進行役の席(部分ユニークインデックス)を空けてから 3 で埋めるため
class ProjectOwnerTransfer
  def initialize(project)
    @project = project
  end

  def accept!
    new_owner_participation = @project.sub_leader_participation
    previous_owner = @project.owner

    @project.transaction do
      new_owner_participation.update!(cancelled_at: Time.current)
      @project.update!(owner: new_owner_participation.user, owner_transfer_requested_at: nil)
      # 元の進行役が退会していると owner は nil(ON DELETE SET NULL)。そのときは席を空けたままにする
      @project.project_participations.create!(user: previous_owner, role: :sub_leader) if previous_owner
    end
  end
end
