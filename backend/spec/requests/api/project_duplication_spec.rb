require "rails_helper"

# POST /api/projects/:project_id/duplication(spec-project-phases-Claude.md §5)。
RSpec.describe "複製して次のシーズンを作る", type: :request do
  let(:owner) { create(:user) }
  let(:tag) { create(:tag, name: "Web") }
  let(:project) do
    create(:project, owner: owner, phase: :done, title: "部室予約アプリ", goal: "予約できる",
                     weekly_hours: 3, contact_method: "Discord", capacity: 5,
                     ends_on: Date.current - 1, retrospective: "できた",
                     deliverable_url: "https://example.com", completed_at: 1.day.ago).tap { _1.tags << tag }
  end

  it "構想で作り、何を作るかと集まり方を写す" do
    sign_in(owner)
    post "/api/projects/#{project.id}/duplication"

    expect(response).to have_http_status(:created)
    copy = Project.find(response.parsed_body["id"])
    expect(copy).to be_phase_concept
    expect(copy.attributes.slice("title", "goal", "weekly_hours", "contact_method", "capacity"))
      .to eq("title" => "部室予約アプリ", "goal" => "予約できる", "weekly_hours" => 3,
             "contact_method" => "Discord", "capacity" => 5)
    expect(copy.tags).to eq([ tag ])
  end

  it "そのシーズンにだけ意味があるものと、人は写さない" do
    create(:project_participation, project: project, role: :sub_leader)
    sign_in(owner)
    post "/api/projects/#{project.id}/duplication"

    copy = Project.find(response.parsed_body["id"])
    expect(copy.attributes.values_at("ends_on", "retrospective", "deliverable_url", "completed_at", "recruiting_since"))
      .to all(be_nil)
    expect(copy.project_participations).to be_empty
  end

  it "要件は見送りを除いて写す" do
    project.requirements.create!(body: "予約できる", priority: :must)
    project.requirements.create!(body: "やめたもの", shelved_at: Time.current)
    sign_in(owner)
    post "/api/projects/#{project.id}/duplication"

    copy = Project.find(response.parsed_body["id"])
    expect(copy.requirements.map(&:body)).to eq([ "予約できる" ])
  end

  it "押した人が進行役になる（副進行役が押したら副進行役）" do
    sub_leader = create(:project_participation, project: project, role: :sub_leader).user
    sign_in(sub_leader)
    post "/api/projects/#{project.id}/duplication"

    expect(Project.find(response.parsed_body["id"]).owner).to eq(sub_leader)
  end

  it "メンバーは 403" do
    sign_in(create(:project_participation, project: project).user)
    post "/api/projects/#{project.id}/duplication"

    expect(response).to have_http_status(:forbidden)
  end
end
