# プロジェクトの要件(spec-v2.2.md §2.9。プロジェクト運営機能の段階1)。
#
# 段階1は「〜できる」の1行と、3段階の優先度だけ。画面ごと・コアループから
# 書き出す案内は段階3で足す(決定事項 §6)。
class CreateProjectRequirements < ActiveRecord::Migration[7.2]
  def change
    create_table :project_requirements do |t|
      # プロジェクトは論理削除しかしないので、CASCADE で困らない
      t.references :project, null: false, foreign_key: { on_delete: :cascade }
      t.string :body, null: false
      # 0:must / 1:nice_to_have / 2:not_this_time
      t.integer :priority, null: false, default: 0
      t.integer :position, null: false, default: 0
      # 見送りは消さずに時刻を入れる。振り返りで計画との差を見せるため(決定事項 §6.3)
      t.datetime :shelved_at
      t.references :created_by, foreign_key: { to_table: :users, on_delete: :nullify }
      t.timestamps
    end
  end
end
