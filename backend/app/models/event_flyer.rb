# イベントのチラシの画像(spec-v2.2.md §2.10、docs/features/spec-event-flyer-Claude.md)。
#
# Active Storage は使わず、PostgreSQL に直接入れる(AGENTS.md §1、決定事項 §12.3)。
# ブラウザで長辺1600px・500KB以下に縮めてから送られてくる。
class EventFlyer < ApplicationRecord
  belongs_to :event

  # サーバーでも上限を見る。ブラウザでの縮小を通らない経路(curl など)があるため
  MAX_BYTE_SIZE = 500 * 1024

  # 先頭のバイト(マジックナンバー)で形式を見分ける。送られた Content-Type は
  # 送る側がいくらでも偽れるので信じない。画像でないものを画像として配らないため
  SIGNATURES = {
    "image/jpeg" => ->(bytes) { bytes.start_with?("\xFF\xD8\xFF".b) },
    "image/png" => ->(bytes) { bytes.start_with?("\x89PNG\r\n\x1A\n".b) },
    # RIFF....WEBP の形。5〜8バイト目はファイルの長さ
    "image/webp" => ->(bytes) { bytes.start_with?("RIFF".b) && bytes.byteslice(8, 4) == "WEBP".b }
  }.freeze

  validates :data, presence: true
  validates :byte_size, numericality: { less_than_or_equal_to: MAX_BYTE_SIZE }
  validates :content_type, inclusion: { in: SIGNATURES.keys }

  # 見分けられなければ nil
  def self.detect_content_type(bytes)
    SIGNATURES.find { |_type, matches| matches.call(bytes) }&.first
  end

  # 載せ直しは同じ行を上書きする(event_id は UNIQUE)
  def self.store!(event, bytes)
    flyer = find_or_initialize_by(event: event)
    flyer.update!(data: bytes, content_type: detect_content_type(bytes), byte_size: bytes.bytesize)
    flyer
  end
end
