require "rails_helper"

# PATCH /api/projects/:project_id/participations/:id(docs/api-spec.md §3)。
RSpec.describe "参加者の役割を変える", type: :request do
  let(:owner) { create(:user) }
  let(:project) { create(:project, owner: owner) }
  let!(:member) { create(:project_participation, project: project) }

  def patch_role(participation, role)
    patch "/api/projects/#{project.id}/participations/#{participation.id}", params: { role: role }, as: :json
  end

  it "進行役はコアの印を付けられる" do
    sign_in(owner)
    patch_role(member, "core")

    expect(response).to have_http_status(:ok)
    expect(member.reload).to be_role_core
  end

  it "進行役は副進行役を決められる" do
    sign_in(owner)
    patch_role(member, "sub_leader")

    expect(response).to have_http_status(:ok)
    expect(member.reload).to be_role_sub_leader
  end

  describe "副進行役ができること" do
    let!(:sub_leader) { create(:project_participation, project: project, role: :sub_leader) }

    before { sign_in(sub_leader.user) }

    it "コアの印は付けられる" do
      patch_role(member, "core")

      expect(response).to have_http_status(:ok)
    end

    # 進行役の知らないうちに代わりが変わらないようにする(spec-v2.2.md §4.1)
    it "自分の席を他人に渡せない" do
      patch_role(member, "sub_leader")

      expect(response).to have_http_status(:forbidden)
    end

    it "自分を副進行役から外せない" do
      patch_role(sub_leader, "member")

      expect(response).to have_http_status(:forbidden)
      expect(sub_leader.reload).to be_role_sub_leader
    end
  end

  it "副進行役がいるところに2人目は置けず 422" do
    create(:project_participation, project: project, role: :sub_leader)
    sign_in(owner)
    patch_role(member, "sub_leader")

    expect(response).to have_http_status(:unprocessable_content)
    expect(member.reload).to be_role_member
  end

  it "副進行役を外すと、引き継ぎの頼みは取り消す" do
    sub_leader = create(:project_participation, project: project, role: :sub_leader)
    project.update!(owner_transfer_requested_at: 1.hour.ago)
    sign_in(owner)
    patch_role(sub_leader, "member")

    expect(project.reload.owner_transfer_requested_at).to be_nil
  end

  it "コアやメンバーは 403" do
    core = create(:project_participation, project: project, role: :core)
    sign_in(core.user)
    patch_role(member, "core")

    expect(response).to have_http_status(:forbidden)
  end

  it "知らない役割は 422" do
    sign_in(owner)
    patch_role(member, "helper")

    expect(response).to have_http_status(:unprocessable_content)
  end

  it "別のプロジェクトの参加は 404" do
    other = create(:project_participation)
    sign_in(owner)
    patch_role(other, "core")

    expect(response).to have_http_status(:not_found)
  end

  it "抜けた人は 404" do
    member.approve_withdrawal!
    sign_in(owner)
    patch_role(member, "core")

    expect(response).to have_http_status(:not_found)
  end
end
