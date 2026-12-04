require "rails_helper"

RSpec.describe "プロジェクトの参加申請と参加者一覧", type: :request do
  let(:member) { create(:user) }
  let(:other) { create(:user, name: "佐藤花子") }
  let(:project) { create(:project, capacity: 2) }

  describe "参加者一覧の公開範囲" do
    # T2-2 の完了条件。プロジェクトは一覧・詳細ともログイン必須なので、
    # 未ログインでは参加者一覧どころかレスポンス自体が返らない
    it "未ログインでは詳細を取得できず 401 を返す" do
      create(:project_participation, project: project, user: other)

      get "/api/projects/#{project.id}"

      expect(response).to have_http_status(:unauthorized)
    end

    it "ログイン時は participants と current_user_joined を返す" do
      create(:project_participation, project: project, user: other)
      sign_in(member)

      get "/api/projects/#{project.id}"

      body = response.parsed_body
      expect(body["participants"].map { _1["id"] }).to eq([ other.id ])
      expect(body["current_user_joined"]).to be(false)
    end

    it "自分が参加していれば current_user_joined が true になる" do
      create(:project_participation, project: project, user: member)
      sign_in(member)

      get "/api/projects/#{project.id}"

      expect(response.parsed_body["current_user_joined"]).to be(true)
    end
  end

  describe "POST /api/projects/:project_id/participation" do
    it "未ログインでは 401 を返す" do
      post "/api/projects/#{project.id}/participation"

      expect(response).to have_http_status(:unauthorized)
    end

    # 承認を待たずに参加になり、役割はメンバーから始まる(spec-v2.2.md §2.6)
    it "参加するとすぐにメンバーとして加わる" do
      sign_in(member)

      post "/api/projects/#{project.id}/participation"

      expect(response).to have_http_status(:created)
      participation = project.project_participations.last
      expect(participation.user).to eq(member)
      expect(participation).to be_role_member
    end

    # **脱退が owner を弾いているので、参加も弾く**(Issue #307)。
    # 片方だけ通ると「参加はできるが抜けられない」状態を作れてしまう
    it "主催者は参加表明できない" do
      sign_in(project.owner)

      expect {
        post "/api/projects/#{project.id}/participation"
      }.not_to change(ProjectParticipation, :count)

      expect(response).to have_http_status(:unprocessable_content)
      expect(response.parsed_body.dig("error", "message")).to eq("主催者は参加表明できません")
    end

    it "二重に申請すると 422 を返す" do
      create(:project_participation, project: project, user: member)
      sign_in(member)

      expect {
        post "/api/projects/#{project.id}/participation"
      }.not_to change(ProjectParticipation, :count)

      expect(response).to have_http_status(:unprocessable_content)
    end

    # 同時に2回押されると、アプリ層の確認を2本とも通り抜ける。
    # そのときは UNIQUE(project_id, user_id) が弾き、422 で返す
    it "アプリ層の確認をすり抜けても、DB が二重参加を弾いて 422 を返す" do
      create(:project_participation, project: project, user: member)
      allow_any_instance_of(Api::ProjectParticipationsController)
        .to receive(:already_joined?).and_return(false)
      sign_in(member)

      expect {
        post "/api/projects/#{project.id}/participation"
      }.not_to change(ProjectParticipation, :count)

      expect(response).to have_http_status(:unprocessable_content)
    end

    it "定員を超えると 422 を返す" do
      2.times { create(:project_participation, project: project, user: create(:user)) }
      sign_in(member)

      post "/api/projects/#{project.id}/participation"

      expect(response).to have_http_status(:unprocessable_content)
    end

    # 段階1から、参加は募集中(追加募集を含む)だけ(spec-project-phases-Claude.md §2)
    it "募集していないプロジェクトには 422" do
      closed = create(:project, phase: :executing, recruiting_since: nil)
      sign_in(member)

      post "/api/projects/#{closed.id}/participation"

      expect(response).to have_http_status(:unprocessable_content)
      expect(response.parsed_body["error"]["message"]).to include("募集していません")
    end

    it "追加募集中なら、実行フェーズでも参加できる" do
      additional = create(:project, phase: :executing, recruiting_since: 1.day.ago)
      sign_in(member)

      post "/api/projects/#{additional.id}/participation"

      expect(response).to have_http_status(:created)
    end

    it "この参加で定員に達したら募集を閉じる" do
      create(:project_participation, project: project, user: create(:user))
      sign_in(member)

      post "/api/projects/#{project.id}/participation"

      expect(response).to have_http_status(:created)
      expect(project.reload.recruitment_open?).to be(false)
      expect(project).to be_recruitment_closed_by_capacity
    end

    it "capacity が nil なら何人でも参加できる" do
      unlimited = create(:project, capacity: nil)
      3.times { create(:project_participation, project: unlimited, user: create(:user)) }
      sign_in(member)

      post "/api/projects/#{unlimited.id}/participation"

      expect(response).to have_http_status(:created)
    end

    it "論理削除済みのプロジェクトには参加できず 404 を返す" do
      project.trashed!
      sign_in(member)

      post "/api/projects/#{project.id}/participation"

      expect(response).to have_http_status(:not_found)
    end
  end

  # 脱退APIは作らない(MVP対象外。rails console で対応。docs/api-spec.md §3)
  it "脱退APIは存在しない" do
    sign_in(member)

    delete "/api/projects/#{project.id}/participation"

    expect(response).to have_http_status(:not_found)
  end
end
