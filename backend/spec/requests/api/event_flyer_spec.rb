require "rails_helper"

# イベントのチラシ(docs/api-spec.md §2「イベントのチラシ」)。
RSpec.describe "/api/events/:event_id/flyer", type: :request do
  let(:owner) { create(:user) }
  let(:event) { create(:event, owner: owner) }
  let(:path) { "/api/events/#{event.id}/flyer" }
  let(:png) { "\x89PNG\r\n\x1A\n".b + ("\x00".b * 100) }

  # 本文に画像のバイト列をそのまま送る。Content-Type はわざと偽れるようにしておく
  def put_flyer(bytes, content_type: "image/png")
    put path, params: bytes, headers: { "CONTENT_TYPE" => content_type }
  end

  describe "PUT（載せる）" do
    it "owner は載せられ、詳細に flyer_url が入る" do
      sign_in(owner)
      put_flyer(png)

      expect(response).to have_http_status(:ok)
      expect(response.parsed_body["flyer_url"]).to match(%r{\A/api/events/#{event.id}/flyer\?v=\d+\z})
      expect(event.reload.flyer.content_type).to eq("image/png")
    end

    it "管理者も載せられる" do
      sign_in(create(:user, role: :admin))
      put_flyer(png)

      expect(response).to have_http_status(:ok)
    end

    it "owner でも管理者でもない人は 403" do
      sign_in(create(:user))
      put_flyer(png)

      expect(response).to have_http_status(:forbidden)
      expect(event.reload.flyer).to be_nil
    end

    it "未ログインは 401" do
      put_flyer(png)

      expect(response).to have_http_status(:unauthorized)
    end

    # Content-Type を image/png と偽っても、中身で見分けて断る
    it "画像でない中身は 415" do
      sign_in(owner)
      put_flyer("<svg onload=alert(1)></svg>")

      expect(response).to have_http_status(:unsupported_media_type)
    end

    it "500KB を超えると 413" do
      sign_in(owner)
      put_flyer(png + ("\x00".b * EventFlyer::MAX_BYTE_SIZE))

      expect(response).to have_http_status(:content_too_large)
    end
  end

  describe "GET（見る）" do
    before { EventFlyer.store!(event, png) }

    it "未ログインでも見られ、見分けた形式で返す" do
      get path

      expect(response).to have_http_status(:ok)
      expect(response.media_type).to eq("image/png")
      expect(response.headers["X-Content-Type-Options"]).to eq("nosniff")
      expect(response.body.b).to eq(png)
    end

    it "論理削除したイベントのチラシは 404" do
      event.trashed!
      get path

      expect(response).to have_http_status(:not_found)
    end

    it "チラシの無いイベントは 404" do
      get "/api/events/#{create(:event).id}/flyer"

      expect(response).to have_http_status(:not_found)
    end
  end

  describe "DELETE（外す）" do
    it "owner は外せて、flyer_url は null になる" do
      EventFlyer.store!(event, png)
      sign_in(owner)
      delete path

      expect(response).to have_http_status(:ok)
      expect(response.parsed_body["flyer_url"]).to be_nil
    end

    it "チラシが無ければ 404" do
      sign_in(owner)
      delete path

      expect(response).to have_http_status(:not_found)
    end
  end

  describe "イベントの JSON" do
    it "一覧で、チラシの無いイベントは flyer_url が null" do
      event
      get "/api/events"

      expect(response.parsed_body["events"].first).to include("flyer_url" => nil, "signage_message" => nil)
    end

    it "サイネージでの一言を作成で受け付けて返す" do
      sign_in(owner)
      post "/api/events", params: { event: attributes_for(:event).merge(signage_message: "部室で一緒に作ろう") }, as: :json

      expect(response.parsed_body["signage_message"]).to eq("部室で一緒に作ろう")
    end
  end
end
