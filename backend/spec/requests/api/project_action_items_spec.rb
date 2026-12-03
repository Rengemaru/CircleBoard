require "rails_helper"

# 段階1で足した要対応の4種類(spec-project-phases-Claude.md §6、api-spec.md §5.5)。
RSpec.describe "プロジェクトの運営の要対応", type: :request do
  let(:owner) { create(:user) }

  def items_for(user, type = nil)
    sign_in(user)
    get "/api/notifications"
    items = response.parsed_body["items"]
    type ? items.select { _1["type"] == type } : items
  end

  describe "project_next_step（次にやること）" do
    it "構想で足りない項目を返す" do
      project = create(:project, owner: owner, phase: :concept, ends_on: nil)

      item = items_for(owner, "project_next_step").first
      expect(item).to include("project" => { "id" => project.id, "title" => project.title },
                              "phase" => "concept", "missing" => [ "ends_on" ])
    end

    # 参加者は進行役が埋められるものではない
    it "募集で参加者がいないだけなら出さない" do
      create(:project, owner: owner, phase: :recruiting)

      expect(items_for(owner, "project_next_step")).to be_empty
    end

    # 移行したプロジェクトには空欄が残る(決定事項 §12.5)
    it "通ってきたフェーズの必須が空なら出す" do
      create(:project, owner: owner, phase: :executing, goal: nil)

      missing = items_for(owner, "project_next_step").first["missing"]
      expect(missing).to include("goal", "sub_leader", "core_members", "task_location")
    end

    it "ほかの人には出さない" do
      create(:project, owner: owner, phase: :concept, ends_on: nil)

      expect(items_for(create(:user))).to be_empty
    end
  end

  describe "project_recruitment_check（まだ募集しますか？）" do
    it "募集を始めて30日を過ぎたら出す" do
      create(:project, owner: owner, phase: :recruiting, recruiting_since: 31.days.ago)

      expect(items_for(owner, "project_recruitment_check").size).to eq(1)
    end

    it "30日より前は出さない" do
      create(:project, owner: owner, phase: :recruiting, recruiting_since: 29.days.ago)

      expect(items_for(owner, "project_recruitment_check")).to be_empty
    end

    # 37日で募集していないとみなすので、聞く意味がなくなる
    it "37日を過ぎたら出さない" do
      create(:project, owner: owner, phase: :recruiting, recruiting_since: 38.days.ago)

      expect(items_for(owner, "project_recruitment_check")).to be_empty
    end
  end

  describe "project_end_date_passed（終わる日を過ぎた）" do
    it "実行中で終わる日が昨日なら出す" do
      create(:project, owner: owner, phase: :executing, ends_on: Date.current - 1)

      expect(items_for(owner, "project_end_date_passed").first["ends_on"]).to eq((Date.current - 1).iso8601)
    end

    it "終わる日が今日なら、まだ出さない" do
      create(:project, owner: owner, phase: :executing, ends_on: Date.current)

      expect(items_for(owner, "project_end_date_passed")).to be_empty
    end

    it "完了したプロジェクトには出さない" do
      create(:project, owner: owner, phase: :done, ends_on: Date.current - 1, retrospective: "できた")

      expect(items_for(owner)).to be_empty
    end
  end

  describe "project_owner_transfer（進行役を引き継いでほしい）" do
    let(:project) { create(:project, owner: owner, owner_transfer_requested_at: 1.hour.ago) }

    it "副進行役に出す" do
      sub_leader = create(:project_participation, project: project, role: :sub_leader).user

      item = items_for(sub_leader, "project_owner_transfer").first
      expect(item["owner"]["id"]).to eq(owner.id)
    end

    it "ほかのメンバーには出さない" do
      create(:project_participation, project: project, role: :sub_leader)
      member = create(:project_participation, project: project, role: :core).user

      expect(items_for(member, "project_owner_transfer")).to be_empty
    end
  end

  # 副進行役も承認・却下できるようになった(spec-v2.2.md §4.1)
  it "脱退申請は副進行役にも出す" do
    project = create(:project, owner: owner)
    sub_leader = create(:project_participation, project: project, role: :sub_leader).user
    create(:project_participation, project: project).request_withdrawal!

    expect(items_for(sub_leader, "project_withdrawal").size).to eq(1)
  end
end
