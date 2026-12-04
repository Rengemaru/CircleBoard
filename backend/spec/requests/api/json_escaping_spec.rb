require "rails_helper"

# JSON のレスポンスで < > & と U+2028(行区切り)をエスケープしていること。
#
# Rails 8.1 の既定(escape_json_responses = false など)はエスケープしない。
# 読み取った値は同じだが、レスポンスのバイト列が変わるので、変えるかはオーナーが
# 決める(AGENTS.md §3-1、#340)。決めずに load_defaults を上げてしまわないよう、
# 今の形をここで固定している。変えると決めたら、このテストを書き換える
RSpec.describe "JSON のエスケープ", type: :request do
  let(:line_separator) { [ 0x2028 ].pack("U") }
  let(:bs) { 92.chr } # バックスラッシュ

  it "イベントの詳細で、タイトルの < > & と U+2028 をエスケープして返す" do
    title = "<b>LT&懇親会#{line_separator}</b>"
    event = create(:event, title: title)

    get "/api/events/#{event.id}"

    escaped = "#{bs}u003cb#{bs}u003eLT#{bs}u0026懇親会#{bs}u2028#{bs}u003c/b#{bs}u003e"
    expect(response.body).to include(%("title":"#{escaped}"))
    expect(response.parsed_body["title"]).to eq(title)
  end
end
