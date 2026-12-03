# イベントのチラシの画像と、サイネージでの一言(spec-v2.2.md §2.2・§2.10、
# docs/features/spec-event-flyer-Claude.md)。
#
# 画像を events の列にしないのは、一覧や注目スコアの計算で Event を読むたびに
# 数百KBの画像まで読んでしまうため。別のテーブルなら、画像を返すときだけ読む
class CreateEventFlyersAndAddSignageMessage < ActiveRecord::Migration[7.2]
  def change
    create_table :event_flyers do |t|
      # 1つのイベントに1枚まで(決定事項 §12.3)。UNIQUE で DB が保証する
      t.references :event, null: false, index: { unique: true }, foreign_key: { on_delete: :cascade }
      t.binary :data, null: false
      t.string :content_type, null: false
      t.integer :byte_size, null: false
      t.timestamps
    end

    add_column :events, :signage_message, :string
  end
end
