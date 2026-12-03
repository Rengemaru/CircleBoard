require "rails_helper"

# 募集(docs/features/spec-project-phases-Claude.md §2)。
RSpec.describe Project, type: :model do
  describe "#recruitment_open?" do
    it "募集を始めていなければ false" do
      expect(build(:project, recruiting_since: nil)).not_to be_recruitment_open
    end

    it "始めて30日を過ぎても、返事の猶予7日のうちは true" do
      expect(build(:project, recruiting_since: 36.days.ago)).to be_recruitment_open
    end

    # 列は書き換えないが、募集していないとみなす(spec-v2.2.md §2.3)
    it "始めて37日たったら false" do
      expect(build(:project, recruiting_since: 37.days.ago - 1.minute)).not_to be_recruitment_open
    end
  end

  describe "#close_recruitment" do
    it "募集の時刻を消し、閉じた時刻と理由を入れる" do
      project = build(:project, recruiting_since: 1.day.ago)

      freeze_time do
        project.close_recruitment(:capacity)

        expect(project.recruiting_since).to be_nil
        expect(project.recruitment_closed_at).to eq(Time.current)
        expect(project).to be_recruitment_closed_by_capacity
      end
    end

    # 閉じていないものを閉じたことにすると、「閉じました」の表示が嘘になる
    it "募集していなければ何もしない" do
      project = build(:project, recruiting_since: nil)

      project.close_recruitment(:manual)

      expect(project.recruitment_closed_at).to be_nil
    end
  end
end
