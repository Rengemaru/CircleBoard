require "rails_helper"

# プロジェクトのフェーズとフォームの列(spec-v2.2.md §2.3、
# docs/features/spec-project-phases-Claude.md)。
RSpec.describe Project, type: :model do
  describe "#coarse_status（管理画面とサイネージが使う大まかな状態）" do
    it "立ち上げ・計画・実行を in_progress にまとめる" do
      statuses = %i[concept recruiting kickoff planning executing done].map { build(:project, phase: _1).coarse_status }

      expect(statuses).to eq(%w[concept recruiting in_progress in_progress in_progress completed])
    end
  end

  describe "フォームの列の形" do
    let(:project) { build(:project) }

    it "どれも空のままで保存できる（必須はフェーズを動かすときに見る）" do
      expect(project).to be_valid
    end

    it "週の時間は1〜168の整数" do
      project.weekly_hours = 0
      expect(project).not_to be_valid

      project.weekly_hours = 169
      expect(project).not_to be_valid

      project.weekly_hours = 168
      expect(project).to be_valid
    end

    it "連絡手段と募集する役割は100字まで" do
      project.contact_method = "あ" * 101
      project.recruiting_roles = "あ" * 101

      expect(project).not_to be_valid
      expect(project.errors).to include(:contact_method, :recruiting_roles)
    end

    it "何を作るかは1000字、振り返りは300字まで" do
      project.goal = "あ" * 1001
      project.retrospective = "あ" * 301

      expect(project).not_to be_valid
      expect(project.errors).to include(:goal, :retrospective)
    end

    it "成果物の URL は http か https だけ" do
      project.deliverable_url = "javascript:alert(1)"
      expect(project).not_to be_valid

      project.deliverable_url = "https://example.com"
      expect(project).to be_valid
    end
  end
end
