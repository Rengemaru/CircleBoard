require "rails_helper"

# 進行役の引き継ぎ(docs/api-spec.md §3、spec-project-phases-Claude.md §3.1)。
RSpec.describe "/api/projects/:project_id/owner_transfer", type: :request do
  let(:owner) { create(:user) }
  let(:project) { create(:project, owner: owner) }
  let!(:sub_leader) { create(:project_participation, project: project, role: :sub_leader) }
  let(:path) { "/api/projects/#{project.id}/owner_transfer" }

  describe "POST（頼む）" do
    it "進行役が頼むと、頼んだ時刻が入る" do
      sign_in(owner)
      post path

      expect(response).to have_http_status(:ok)
      expect(project.reload.owner_transfer_requested_at).to be_present
    end

    it "副進行役がいなければ 422" do
      sub_leader.update!(role: :member)
      sign_in(owner)
      post path

      expect(response).to have_http_status(:unprocessable_content)
    end

    # 本人どうしの合意で行う。管理者も代わりに頼めない(spec-v2.2.md §4.1)
    it "管理者は頼めない" do
      sign_in(create(:user, role: :admin))
      post path

      expect(response).to have_http_status(:forbidden)
    end
  end

  describe "PUT（受ける）" do
    before { project.update!(owner_transfer_requested_at: 1.hour.ago) }

    it "副進行役が受けると、進行役と副進行役が入れ替わる" do
      sign_in(sub_leader.user)
      put path

      expect(response).to have_http_status(:ok)
      project.reload
      expect(project.owner).to eq(sub_leader.user)
      expect(project.owner_transfer_requested_at).to be_nil
      # 新しい進行役は参加の行を持たない
      expect(sub_leader.reload).to be_cancelled
      # 元の進行役は副進行役になる
      expect(project.sub_leader_participation.user).to eq(owner)
    end

    it "副進行役でない人は 403" do
      sign_in(owner)
      put path

      expect(response).to have_http_status(:forbidden)
      expect(project.reload.owner).to eq(owner)
    end

    it "頼まれていなければ 422" do
      project.update!(owner_transfer_requested_at: nil)
      sign_in(sub_leader.user)
      put path

      expect(response).to have_http_status(:unprocessable_content)
    end

    # 引き継いだあとは、普通の脱退の申請ができる(spec-project-phases-Claude.md §3.1)
    it "引き継いだ元の進行役は、そのあと脱退を申請できる" do
      sign_in(sub_leader.user)
      put path
      sign_in(owner)
      post "/api/projects/#{project.id}/withdrawal"

      expect(response).to have_http_status(:no_content)
    end
  end

  describe "DELETE（取り消す・断る）" do
    before { project.update!(owner_transfer_requested_at: 1.hour.ago) }

    it "進行役は取り消せる" do
      sign_in(owner)
      delete path

      expect(response).to have_http_status(:ok)
      expect(project.reload.owner_transfer_requested_at).to be_nil
    end

    it "副進行役は断れる" do
      sign_in(sub_leader.user)
      delete path

      expect(project.reload.owner_transfer_requested_at).to be_nil
    end

    it "ほかのメンバーは 403" do
      sign_in(create(:project_participation, project: project).user)
      delete path

      expect(response).to have_http_status(:forbidden)
    end
  end

  describe "詳細に返る役割と引き継ぎ" do
    it "副進行役、参加者の役割、自分の役割を返す" do
      sign_in(owner)
      get "/api/projects/#{project.id}"

      body = response.parsed_body
      expect(body["sub_leader"]["id"]).to eq(sub_leader.user_id)
      expect(body["participants"].first).to include("participation_id" => sub_leader.id, "role" => "sub_leader")
      expect(body["current_user_role"]).to eq("owner")
      expect(body["owner_transfer_requested"]).to be(false)
    end

    it "メンバーには owner_transfer_requested をキーごと返さない" do
      member = create(:project_participation, project: project, role: :core).user
      sign_in(member)
      get "/api/projects/#{project.id}"

      expect(response.parsed_body["current_user_role"]).to eq("core")
      expect(response.parsed_body).not_to have_key("owner_transfer_requested")
    end
  end

  it "副進行役の脱退を承認すると、引き継ぎの頼みは取り消す" do
    project.update!(owner_transfer_requested_at: 1.hour.ago)

    sub_leader.approve_withdrawal!

    expect(project.reload.owner_transfer_requested_at).to be_nil
  end
end
