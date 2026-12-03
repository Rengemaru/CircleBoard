require "rails_helper"

# フェーズを1つ進める・1つ戻す(docs/features/spec-project-phases-Claude.md §1.1)。
RSpec.describe ProjectPhaseTransition do
  def transition(project, to)
    described_class.new(project, to: to).tap(&:call)
  end

  # 構想を出るのに要るもの(フェーズ0の必須と、募集フォームの必須)
  let(:ready_fields) do
    { goal: "部室の予約アプリ", ends_on: Date.current + 60, weekly_hours: 3, contact_method: "Discord" }
  end

  describe "構想 → 募集" do
    it "必須が揃っていれば進み、募集を始める" do
      project = create(:project, phase: :concept, **ready_fields)

      freeze_time do
        expect(transition(project, :recruiting).error).to be_nil
        expect(project.reload).to be_phase_recruiting
        expect(project.recruiting_since).to eq(Time.current)
        expect(project).to be_recruiting # status も合わせる
      end
    end

    it "足りない項目があれば進まず、その名前を返す" do
      project = create(:project, phase: :concept, goal: "部室の予約アプリ",
                                 ends_on: nil, weekly_hours: nil, contact_method: nil)

      result = transition(project, :recruiting)

      expect(result.missing).to contain_exactly("ends_on", "weekly_hours", "contact_method")
      expect(project.reload).to be_phase_concept
    end
  end

  describe "募集 → 立ち上げ" do
    let(:project) { create(:project, phase: :recruiting, recruiting_since: 1.day.ago) }

    it "進行役以外の参加者がいなければ進まない" do
      expect(transition(project, :kickoff).missing).to eq([ "participants" ])
    end

    it "参加者がいれば進み、募集を閉じる" do
      create(:project_participation, project: project)

      transition(project, :kickoff)

      project.reload
      expect(project).to be_phase_kickoff
      expect(project.recruiting_since).to be_nil
      expect(project).to be_recruitment_closed_by_kickoff
    end
  end

  describe "立ち上げ → 計画" do
    let(:project) { create(:project, phase: :kickoff) }

    it "副進行役・コア2人以上・タスクの置き場所・要件がなければ、すべて返す" do
      create(:project_participation, project: project)

      expect(transition(project, :planning).missing)
        .to contain_exactly("sub_leader", "core_members", "task_location", "requirements")
    end

    # 進行役が1人目、副進行役が2人目のコアとして数える
    it "副進行役・タスクの置き場所・要件が揃えば進む" do
      create(:project_participation, project: project, role: :sub_leader)
      project.requirements.create!(body: "予約できる")
      project.update!(task_location: :circleboard)

      expect(transition(project, :planning).missing).to be_empty
      expect(project.reload).to be_phase_planning
    end
  end

  describe "実行 → 完了" do
    let(:project) { create(:project, phase: :executing) }

    it "振り返りがなければ進まない" do
      expect(transition(project, :done).missing).to eq([ "retrospective" ])
    end

    it "振り返りがあれば進み、完了の時刻を入れる" do
      project.update!(retrospective: "動くものができた")

      freeze_time do
        transition(project, :done)
        expect(project.reload.completed_at).to eq(Time.current)
        expect(project).to be_completed # status も合わせる
      end
    end
  end

  describe "戻す" do
    it "条件を見ずに1つ戻せる" do
      project = create(:project, phase: :kickoff)

      expect(transition(project, :recruiting).error).to be_nil
      expect(project.reload).to be_phase_recruiting
    end

    it "完了から戻すと、完了の時刻を消す" do
      project = create(:project, phase: :done, completed_at: 1.day.ago)

      transition(project, :executing)

      expect(project.reload.completed_at).to be_nil
    end

    it "募集から構想に戻すと募集を閉じ、参加者は残す" do
      project = create(:project, phase: :recruiting, recruiting_since: 1.day.ago)
      create(:project_participation, project: project)

      transition(project, :concept)

      project.reload
      expect(project.recruiting_since).to be_nil
      expect(project.active_project_participations.size).to eq(1)
    end
  end

  it "隣でないフェーズには動かせない" do
    project = create(:project, phase: :concept, **ready_fields)

    result = transition(project, :kickoff)

    expect(result.error).to be_present
    expect(project.reload).to be_phase_concept
  end

  it "知らないフェーズは受け付けない" do
    project = create(:project, phase: :concept)

    expect(transition(project, :unknown).error).to be_present
  end
end
