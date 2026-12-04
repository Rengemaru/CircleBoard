require "rails_helper"

# 募集を始める・閉じる(docs/api-spec.md §3「フェーズと運営の操作」)。
RSpec.describe "/api/projects/:project_id/recruitment", type: :request do
  let(:owner) { create(:user) }
  let(:project) { create(:project, owner: owner, phase: :executing, recruiting_since: nil) }

  describe "POST（始める・追加募集・続ける）" do
    it "進行役は実行フェーズで追加募集を始められる" do
      sign_in(owner)

      freeze_time do
        post "/api/projects/#{project.id}/recruitment"

        expect(response).to have_http_status(:ok)
        expect(project.reload.recruiting_since).to eq(Time.current)
      end
    end

    # 「まだ募集しますか？」への「続ける」も同じ。30日をここから数え直す
    it "募集中にもう一度押すと、募集の時刻を今にする" do
      project.update!(recruiting_since: 31.days.ago)
      sign_in(owner)

      post "/api/projects/#{project.id}/recruitment"

      expect(project.reload.recruiting_since).to be > 1.minute.ago
    end

    it "完了のプロジェクトでは 422" do
      project.update!(phase: :done)
      sign_in(owner)

      post "/api/projects/#{project.id}/recruitment"

      expect(response).to have_http_status(:unprocessable_content)
    end

    it "メンバーは 403" do
      member = create(:project_participation, project: project).user
      sign_in(member)

      post "/api/projects/#{project.id}/recruitment"

      expect(response).to have_http_status(:forbidden)
    end
  end

  describe "DELETE（閉じる）" do
    it "副進行役は閉じられて、理由は手で閉じた（manual）になる" do
      project.update!(recruiting_since: 1.day.ago)
      sub_leader = create(:project_participation, project: project, role: :sub_leader).user
      sign_in(sub_leader)

      delete "/api/projects/#{project.id}/recruitment"

      expect(response).to have_http_status(:ok)
      expect(project.reload.recruitment_open?).to be(false)
      expect(project).to be_recruitment_closed_by_manual
    end

    it "募集していなければ 422" do
      sign_in(owner)

      delete "/api/projects/#{project.id}/recruitment"

      expect(response).to have_http_status(:unprocessable_content)
    end
  end

  describe "詳細に返る募集の状態" do
    it "募集中かと、最後に閉じた時刻と理由を返す" do
      project.update!(recruiting_since: 1.day.ago)
      sign_in(owner)
      delete "/api/projects/#{project.id}/recruitment"

      get "/api/projects/#{project.id}"

      body = response.parsed_body
      expect(body["recruiting"]).to be(false)
      expect(body["recruitment_closed"]["reason"]).to eq("manual")
      expect(body["recruitment_closed"]["at"]).to be_present
    end

    it "一度も閉じていなければ recruitment_closed は null" do
      project.update!(recruiting_since: 1.day.ago)
      sign_in(owner)

      get "/api/projects/#{project.id}"

      expect(response.parsed_body["recruiting"]).to be(true)
      expect(response.parsed_body["recruitment_closed"]).to be_nil
    end
  end
end
