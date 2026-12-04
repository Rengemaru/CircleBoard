require "rails_helper"

# フェーズのフォームの列を直す・返す(docs/api-spec.md §3)。
RSpec.describe "プロジェクトのフォームの列", type: :request do
  let(:owner) { create(:user) }
  let(:project) { create(:project, owner: owner, phase: :kickoff) }

  def patch_project(attrs)
    patch "/api/projects/#{project.id}", params: { project: attrs }, as: :json
  end

  it "進行役はフォームの列を直せて、詳細に返る" do
    sign_in(owner)
    patch_project(goal: "部室を予約できるアプリ", ends_on: "2027-03-31", weekly_hours: 4,
                  contact_method: "Discord", recruiting_roles: "フロントエンド・未経験OK",
                  task_location: "circleboard", retrospective: "動いた", deliverable_url: "https://example.com")

    expect(response).to have_http_status(:ok)
    expect(response.parsed_body).to include(
      "goal" => "部室を予約できるアプリ", "ends_on" => "2027-03-31", "weekly_hours" => 4,
      "contact_method" => "Discord", "recruiting_roles" => "フロントエンド・未経験OK",
      "task_location" => "circleboard", "retrospective" => "動いた", "deliverable_url" => "https://example.com"
    )
  end

  # 段階6(GitHub 連携)までは選べない(spec-v2.2.md §2.3)
  it "タスクの置き場所に GitHub を選ぶと 422" do
    sign_in(owner)
    patch_project(task_location: "github")

    expect(response).to have_http_status(:unprocessable_content)
    expect(project.reload.task_location).to be_nil
  end

  it "知らない置き場所は 422（500 にしない）" do
    sign_in(owner)
    patch_project(task_location: "notion")

    expect(response).to have_http_status(:unprocessable_content)
  end

  it "未入力の列は null で返る" do
    sign_in(owner)
    get "/api/projects/#{project.id}"

    expect(response.parsed_body.values_at("task_location", "retrospective", "completed_at")).to all(be_nil)
  end
end
