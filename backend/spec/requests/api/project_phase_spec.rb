require "rails_helper"

# PUT /api/projects/:project_id/phase(docs/api-spec.md §3「フェーズと運営の操作」)。
# 条件と一緒に起きることは spec/services/project_phase_transition_spec.rb で見る。
# ここは権限と HTTP の形を見る。
RSpec.describe "PUT /api/projects/:project_id/phase", type: :request do
  let(:owner) { create(:user) }
  let(:project) { create(:project, owner: owner, phase: :executing) }

  def put_phase(phase)
    put "/api/projects/#{project.id}/phase", params: { phase: phase }, as: :json
  end

  it "進行役は動かせて、更新後の詳細を返す" do
    sign_in(owner)
    put_phase("planning")

    expect(response).to have_http_status(:ok)
    expect(response.parsed_body["phase"]).to eq("planning")
  end

  it "副進行役も動かせる" do
    sub_leader = create(:project_participation, project: project, role: :sub_leader).user
    sign_in(sub_leader)
    put_phase("planning")

    expect(response).to have_http_status(:ok)
  end

  it "管理者も動かせる" do
    sign_in(create(:user, role: :admin))
    put_phase("planning")

    expect(response).to have_http_status(:ok)
  end

  it "コアやメンバーは 403" do
    core = create(:project_participation, project: project, role: :core).user
    sign_in(core)
    put_phase("planning")

    expect(response).to have_http_status(:forbidden)
    expect(project.reload).to be_phase_executing
  end

  it "足りない項目があれば 422 で missing を返す" do
    sign_in(owner)
    put_phase("done")

    expect(response).to have_http_status(:unprocessable_content)
    expect(response.parsed_body["error"]["code"]).to eq("unprocessable_entity")
    expect(response.parsed_body["error"]["missing"]).to eq([ "retrospective" ])
  end

  it "隣でないフェーズは 422" do
    sign_in(owner)
    put_phase("recruiting")

    expect(response).to have_http_status(:unprocessable_content)
  end

  it "ほかの人の構想は 404" do
    concept = create(:project, phase: :concept)
    sign_in(owner)
    put "/api/projects/#{concept.id}/phase", params: { phase: "recruiting" }, as: :json

    expect(response).to have_http_status(:not_found)
  end

  it "未ログインは 401" do
    put_phase("planning")

    expect(response).to have_http_status(:unauthorized)
  end
end
