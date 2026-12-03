# プロジェクトの要件。「〜できる」の1行(spec-v2.2.md §2.9)。
class ProjectRequirement < ApplicationRecord
  # 「今回はやらない」は、書いておく「やらないこと」の一覧。
  # 見送り(shelved_at)とは別の軸で、こちらは書いたあとにやめたもの
  #
  # validate: true で、知らない値を ArgumentError(500)ではなく検証エラー(422)にする
  enum :priority, { must: 0, nice_to_have: 1, not_this_time: 2 }, validate: true

  belongs_to :project
  belongs_to :created_by, class_name: "User", optional: true

  # 「〜できる」の1行。長くなるのは「と」で2つをつないでいるときなので、分けてもらう
  MAX_BODY_LENGTH = 80

  validates :body, presence: true, length: { maximum: MAX_BODY_LENGTH }

  scope :kept, -> { where(shelved_at: nil) }
  scope :ordered, -> { order(:position, :id) }

  def shelved? = shelved_at.present?
end
