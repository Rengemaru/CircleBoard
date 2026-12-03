# プロジェクトを6つのフェーズで管理する(spec-v2.2.md §2.3、
# docs/features/spec-project-phases-Claude.md。プロジェクト運営機能の段階1)。
#
# **status はまだ消さない。** フロントが phase に切り替わるまでは両方を持ち、
# 切り替えた PR の次で消す。1本の PR で列の置き換えと画面の書き換えを
# 同時にやると 300 行に収まらないため(AGENTS.md §11-1)。
#
# フォームの列はすべて NULL可。必須は「そのフェーズを出る(入る)とき」だけに
# 求めるので、今あるプロジェクトを移行したときに空欄が残っても保存できる必要がある。
class AddPhaseAndFormColumnsToProjects < ActiveRecord::Migration[7.2]
  def up
    change_table :projects, bulk: true do |t|
      t.integer :phase, null: false, default: 0
      t.text :goal
      t.date :ends_on
      t.integer :weekly_hours
      t.string :contact_method
      t.string :recruiting_roles
      t.datetime :recruiting_since
      t.datetime :recruitment_closed_at
      t.integer :recruitment_close_reason
      t.integer :task_location
      t.datetime :owner_transfer_requested_at
      t.text :retrospective
      t.string :deliverable_url
      t.datetime :completed_at
    end

    # 移行(決定事項 §12.5)。モデルを使わずに SQL で書くのは、あとで
    # Project の enum や検証が変わっても、このマイグレーションが同じ結果になるようにするため。
    #
    #   status 0:recruiting  → phase 1:recruiting。募集の30日はここから数える
    #   status 1:in_progress → phase 4:executing
    #   status 2:completed   → phase 5:done。completed_at は入れない
    #                          (移行したものをサイネージの「完成！」に出さない)
    execute <<~SQL
      UPDATE projects
      SET phase = CASE status WHEN 0 THEN 1 WHEN 1 THEN 4 WHEN 2 THEN 5 END,
          recruiting_since = CASE status WHEN 0 THEN NOW() END
    SQL

    add_index :projects, %i[phase visibility]
  end

  def down
    remove_index :projects, %i[phase visibility]
    change_table :projects, bulk: true do |t|
      t.remove :phase, :goal, :ends_on, :weekly_hours, :contact_method,
               :recruiting_roles, :recruiting_since, :recruitment_closed_at,
               :recruitment_close_reason, :task_location,
               :owner_transfer_requested_at, :retrospective, :deliverable_url,
               :completed_at
    end
  end
end
