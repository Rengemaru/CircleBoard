require "rails_helper"

# 参加者の役割(spec-v2.2.md §2.6)。
RSpec.describe ProjectParticipation, type: :model do
  let(:project) { create(:project) }

  it "役割の初期値はメンバー" do
    expect(create(:project_participation, project: project)).to be_role_member
  end

  describe "副進行役は1プロジェクトに1人まで（DB で保証する）" do
    before { create(:project_participation, project: project, role: :sub_leader) }

    it "2人目の副進行役は保存できない" do
      expect {
        create(:project_participation, project: project, role: :sub_leader)
      }.to raise_error(ActiveRecord::RecordNotUnique)
    end

    it "抜けた副進行役は数えないので、新しい副進行役を置ける" do
      project.project_participations.role_sub_leader.first.approve_withdrawal!

      expect {
        create(:project_participation, project: project, role: :sub_leader)
      }.not_to raise_error
    end

    it "別のプロジェクトにはそれぞれ副進行役を置ける" do
      expect {
        create(:project_participation, project: create(:project), role: :sub_leader)
      }.not_to raise_error
    end

    it "コアは何人でも置ける" do
      expect {
        2.times { create(:project_participation, project: project, role: :core) }
      }.not_to raise_error
    end
  end
end
