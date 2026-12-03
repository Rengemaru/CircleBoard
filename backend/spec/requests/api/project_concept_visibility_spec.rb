require "rails_helper"

# 構想（フェーズ0）の公開範囲(spec-v2.2.md §4.1)。
# 構想は進行役の下書きなので、進行役本人と管理者にしか見えない。
# ほかの人には「ないもの」として扱う(403 ではなく 404)。
RSpec.describe "構想のプロジェクトの公開範囲", type: :request do
  let(:owner) { create(:user) }
  let(:other) { create(:user) }
  let(:admin) { create(:user, role: :admin) }
  let!(:concept) { create(:project, owner: owner, phase: :concept, title: "下書き") }
  let!(:recruiting) { create(:project, phase: :recruiting, title: "募集中") }

  def titles
    response.parsed_body["projects"].map { _1["title"] }
  end

  describe "GET /api/projects" do
    it "既定の一覧には、進行役本人にも構想を出さない" do
      sign_in(owner)
      get "/api/projects"

      expect(titles).to eq([ "募集中" ])
    end

    it "進行役は ?phase=concept で自分の構想を取れる" do
      sign_in(owner)
      get "/api/projects", params: { phase: "concept" }

      expect(titles).to eq([ "下書き" ])
    end

    it "ほかの人は ?phase=concept でも他人の構想を取れない" do
      sign_in(other)
      get "/api/projects", params: { phase: "concept" }

      expect(titles).to be_empty
    end

    it "管理者は ?phase=concept で構想を取れる" do
      sign_in(admin)
      get "/api/projects", params: { phase: "concept" }

      expect(titles).to eq([ "下書き" ])
    end

    it "?phase= はカンマ区切りで複数を指定できる" do
      create(:project, phase: :executing, title: "実行中")
      sign_in(other)
      get "/api/projects", params: { phase: "recruiting,executing" }

      expect(titles).to contain_exactly("募集中", "実行中")
    end

    it "知らない ?phase= の値は無視して、既定の一覧を返す" do
      sign_in(other)
      get "/api/projects", params: { phase: "unknown" }

      expect(titles).to eq([ "募集中" ])
    end
  end

  describe "GET /api/projects/:id" do
    it "ほかの人には 404" do
      sign_in(other)
      get "/api/projects/#{concept.id}"

      expect(response).to have_http_status(:not_found)
    end

    it "進行役には 200" do
      sign_in(owner)
      get "/api/projects/#{concept.id}"

      expect(response).to have_http_status(:ok)
    end

    it "管理者には 200" do
      sign_in(admin)
      get "/api/projects/#{concept.id}"

      expect(response).to have_http_status(:ok)
    end
  end

  describe "参加と脱退" do
    it "ほかの人が構想に参加表明すると 404" do
      sign_in(other)
      post "/api/projects/#{concept.id}/participation"

      expect(response).to have_http_status(:not_found)
    end

    # 募集から構想に戻したときは、参加者が残っている(spec-project-phases-Claude.md §1.1)
    it "構想に戻ったプロジェクトの参加者が脱退を申請すると 404" do
      create(:project_participation, project: concept, user: other)
      sign_in(other)
      post "/api/projects/#{concept.id}/withdrawal"

      expect(response).to have_http_status(:not_found)
    end
  end
end
