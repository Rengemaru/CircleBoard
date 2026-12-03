require "rails_helper"

# プロジェクトのフェーズとフォームの列(spec-v2.2.md §2.3、
# docs/features/spec-project-phases-Claude.md)。
RSpec.describe Project, type: :model do
  describe "status から phase を決める（フロントが phase に切り替わるまで）" do
    it "募集中で作ると募集フェーズになり、募集の30日を作った時刻から数える" do
      freeze_time do
        project = create(:project, status: :recruiting)

        expect(project).to be_phase_recruiting
        expect(project.recruiting_since).to eq(Time.current)
      end
    end

    it "status を省いて作っても募集フェーズになる" do
      project = Project.create!(title: "題名", description: "説明", owner: create(:user))

      expect(project).to be_phase_recruiting
    end

    it "進行中にすると実行フェーズになり、募集の時刻を消す" do
      project = create(:project, status: :recruiting)

      project.update!(status: :in_progress)

      expect(project).to be_phase_executing
      expect(project.recruiting_since).to be_nil
    end

    it "完了にすると完了フェーズになる" do
      project = create(:project, status: :in_progress)

      project.update!(status: :completed)

      expect(project).to be_phase_done
    end

    it "phase を直接入れたときは status から決め直さない" do
      project = create(:project, status: :recruiting, phase: :concept)

      expect(project).to be_phase_concept
    end

    it "phase を直接入れて作ったあとでも、status を変えれば合わせる" do
      project = create(:project, status: :recruiting, phase: :recruiting)

      project.update!(status: :in_progress)

      expect(project).to be_phase_executing
    end

    # 30日の数え始めが保存のたびにずれると、「まだ募集しますか？」が出なくなる
    it "status を変えない保存では募集の時刻を動かさない" do
      project = create(:project, status: :recruiting)
      started = project.recruiting_since

      travel 1.day do
        project.update!(title: "題名を直した")
      end

      expect(project.reload.recruiting_since).to eq(started)
    end
  end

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
