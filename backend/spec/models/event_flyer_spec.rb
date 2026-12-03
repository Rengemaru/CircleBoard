require "rails_helper"

# イベントのチラシの画像(docs/features/spec-event-flyer-Claude.md)。
RSpec.describe EventFlyer, type: :model do
  # 先頭のバイトだけ本物の形にした、中身のない画像
  let(:jpeg) { "\xFF\xD8\xFF\xE0".b + ("\x00".b * 100) }
  let(:png) { "\x89PNG\r\n\x1A\n".b + ("\x00".b * 100) }
  let(:webp) { "RIFF".b + [ 100 ].pack("V") + "WEBP".b + ("\x00".b * 100) }
  let(:event) { create(:event) }

  describe ".detect_content_type" do
    it "JPEG・PNG・WebP を先頭のバイトで見分ける" do
      expect([ jpeg, png, webp ].map { described_class.detect_content_type(_1) })
        .to eq(%w[image/jpeg image/png image/webp])
    end

    # Content-Type を偽って送られても、中身が画像でなければ見分けない
    it "画像でないものは nil" do
      expect(described_class.detect_content_type("<svg onload=alert(1)>")).to be_nil
      expect(described_class.detect_content_type("GIF89a".b)).to be_nil
    end

    it "RIFF で始まっても WEBP でなければ nil（WAV など）" do
      expect(described_class.detect_content_type("RIFF".b + [ 100 ].pack("V") + "WAVE".b)).to be_nil
    end
  end

  describe ".store!" do
    it "形式と大きさを入れて保存する" do
      flyer = described_class.store!(event, png)

      expect(flyer.reload).to have_attributes(content_type: "image/png", byte_size: png.bytesize)
    end

    it "載せ直すと同じ行を上書きする（1枚まで）" do
      described_class.store!(event, png)
      described_class.store!(event, jpeg)

      expect(described_class.where(event: event).count).to eq(1)
      expect(event.reload.flyer.content_type).to eq("image/jpeg")
    end

    it "500KB を超えると保存しない" do
      too_big = jpeg + ("\x00".b * EventFlyer::MAX_BYTE_SIZE)

      expect { described_class.store!(event, too_big) }.to raise_error(ActiveRecord::RecordInvalid)
    end

    it "形式が見分けられないものは保存しない" do
      expect { described_class.store!(event, "not an image") }.to raise_error(ActiveRecord::RecordInvalid)
    end
  end

  it "イベントのサイネージでの一言は40字まで" do
    event.signage_message = "あ" * 41

    expect(event).not_to be_valid
  end
end
