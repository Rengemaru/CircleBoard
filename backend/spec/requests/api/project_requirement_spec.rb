require "rails_helper"

# 要件(docs/api-spec.md §3、spec-project-phases-Claude.md §4)。
RSpec.describe "プロジェクトの要件", type: :request do
  let(:owner) { create(:user) }
  let(:project) { create(:project, owner: owner) }
  let(:member) { create(:project_participation, project: project).user }

  describe "POST /api/projects/:id/requirements（足す）" do
    it "参加中のメンバーは足せて、優先度の初期値は必須" do
      sign_in(member)
      post "/api/projects/#{project.id}/requirements", params: { body: "予約を取り消せる" }, as: :json

      expect(response).to have_http_status(:created)
      expect(response.parsed_body).to include("body" => "予約を取り消せる", "priority" => "must", "shelved" => false)
      expect(project.requirements.last.created_by).to eq(member)
    end

    it "足した順に並ぶ" do
      sign_in(owner)
      %w[1つ目 2つ目].each { post "/api/projects/#{project.id}/requirements", params: { body: _1 }, as: :json }

      expect(project.requirements.map(&:body)).to eq(%w[1つ目 2つ目])
    end

    it "参加していない人は 403" do
      sign_in(create(:user))
      post "/api/projects/#{project.id}/requirements", params: { body: "予約できる" }, as: :json

      expect(response).to have_http_status(:forbidden)
    end

    it "81字以上は 422" do
      sign_in(owner)
      post "/api/projects/#{project.id}/requirements", params: { body: "あ" * 81 }, as: :json

      expect(response).to have_http_status(:unprocessable_content)
    end

    it "知らない優先度は 422（500 にしない）" do
      sign_in(owner)
      post "/api/projects/#{project.id}/requirements", params: { body: "予約できる", priority: "later" }, as: :json

      expect(response).to have_http_status(:unprocessable_content)
    end
  end

  describe "PATCH /api/projects/:id/requirements/:id（直す・見送り）" do
    let!(:requirement) { project.requirements.create!(body: "予約できる") }

    def patch_requirement(params)
      patch "/api/projects/#{project.id}/requirements/#{requirement.id}", params: params, as: :json
    end

    it "進行役は優先度を変えられ、更新後の詳細を返す" do
      sign_in(owner)
      patch_requirement(priority: "nice_to_have")

      expect(response).to have_http_status(:ok)
      expect(response.parsed_body["requirements"].first["priority"]).to eq("nice_to_have")
    end

    # 消さずに残す。振り返りで計画との差を見せるため(決定事項 §6.3)
    it "見送りにでき、戻せる" do
      sign_in(owner)
      patch_requirement(shelved: true)
      expect(requirement.reload).to be_shelved

      patch_requirement(shelved: false)
      expect(requirement.reload).not_to be_shelved
    end

    it "メンバーは直せない（403）" do
      sign_in(member)
      patch_requirement(body: "書き換え")

      expect(response).to have_http_status(:forbidden)
      expect(requirement.reload.body).to eq("予約できる")
    end

    it "別のプロジェクトの要件は 404" do
      other = create(:project).requirements.create!(body: "別の要件")
      sign_in(owner)
      patch "/api/projects/#{project.id}/requirements/#{other.id}", params: { body: "x" }, as: :json

      expect(response).to have_http_status(:not_found)
    end
  end

  describe "立ち上げを出る条件" do
    let(:project) { create(:project, owner: owner, phase: :kickoff, task_location: :circleboard) }

    before { create(:project_participation, project: project, role: :sub_leader) }

    it "見送りでない要件がなければ requirements が足りない" do
      project.requirements.create!(body: "見送ったもの", shelved_at: Time.current)

      expect(project.reload.missing_to_advance).to eq([ "requirements" ])
    end

    it "見送りでない要件が1件あれば足りる" do
      project.requirements.create!(body: "予約できる")

      expect(project.reload.missing_to_advance).to be_empty
    end
  end
end
