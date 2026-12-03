# 参加者に役割を持たせ、使わなくなった承認制の列を消す(spec-v2.2.md §2.6、
# docs/features/spec-project-phases-Claude.md §3。プロジェクト運営機能の段階1)。
#
#   0:member … 参加者
#   1:core   … 止まると困る仕事を持つ人の目印。権限はメンバーと同じ
#   2:sub_leader … 副進行役。進行役と同じ操作ができる
#
# 進行役は projects.owner_id で、参加の行を持たない(owner は参加表明できない。Issue #307)。
class AddRoleToProjectParticipations < ActiveRecord::Migration[7.2]
  def up
    add_column :project_participations, :role, :integer, null: false, default: 0

    # 副進行役は1プロジェクトに1人まで。ピン留め(index_events_single_pinned)と同じく、
    # アプリのバグでは破れない形にする。抜けた人は数えない
    add_index :project_participations, :project_id,
              unique: true,
              where: "role = 2 AND cancelled_at IS NULL",
              name: "index_project_participations_single_sub_leader"

    # 承認制は作らないと決めた(決定事項 §12.5)。status は 0:approved 固定、
    # approved_at は常に created_at と同じ値で、どちらも情報を持っていない
    remove_column :project_participations, :status
    remove_column :project_participations, :approved_at
  end

  def down
    add_column :project_participations, :approved_at, :datetime
    add_column :project_participations, :status, :integer, null: false, default: 0
    execute "UPDATE project_participations SET approved_at = created_at"
    change_column_null :project_participations, :approved_at, false

    remove_index :project_participations, name: "index_project_participations_single_sub_leader"
    remove_column :project_participations, :role
  end
end
