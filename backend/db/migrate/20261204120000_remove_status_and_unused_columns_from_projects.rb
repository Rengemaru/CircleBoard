# プロジェクトの status を消し、使わなかった列を消す(spec-v2.2.md §2.3、
# docs/features/spec-project-phases-Claude.md §10 の 11)。
#
#   status            … 6つの phase に置き換えた。画面と API は phase に切り替え済み
#   requires_approval … 🟡 のまま使わなかった。承認制は作らない(決定事項 §12.5)
#   allow_multiple    … 🟡 のまま使わなかった
#   recurrence_type   … 🟡 のまま使わなかった
#
# down で列は戻すが、status の値は phase から近いものを入れ直すだけになる
# (立ち上げ・計画は in_progress)。ほかの3列は既定値で戻る
class RemoveStatusAndUnusedColumnsFromProjects < ActiveRecord::Migration[7.2]
  def up
    change_table :projects, bulk: true do |t|
      t.remove :status, :requires_approval, :allow_multiple, :recurrence_type
    end
  end

  def down
    change_table :projects, bulk: true do |t|
      t.integer :status, null: false, default: 0
      t.boolean :requires_approval, null: false, default: false
      t.boolean :allow_multiple, null: false, default: true
      t.integer :recurrence_type, null: false, default: 0
    end
    execute <<~SQL
      UPDATE projects SET status = CASE WHEN phase = 5 THEN 2 WHEN phase IN (2, 3, 4) THEN 1 ELSE 0 END
    SQL
  end
end
