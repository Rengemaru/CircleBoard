# 複製して次のシーズンを作る(docs/features/spec-project-phases-Claude.md §5)。
#
# 新しいプロジェクトは構想(フェーズ0)で作り、押した人を進行役にする。
# 「終わる日を過ぎた」の要対応の選択肢の1つでもある(決定事項 §4.2)。
#
# 写すのは「何を作るか」と「どう集まるか」まで。人(参加者・役割)と、
# そのシーズンにだけ意味があるもの(終わる日・振り返り・成果物・募集の状態)は写さない。
# 要件(見送りを除く)は、要件のテーブルを足す PR で写すものに加える
class ProjectDuplication
  COPIED_ATTRIBUTES = %w[
    title goal description weekly_hours contact_method meeting_schedule
    activity_schedule recruiting_roles capacity
  ].freeze

  def initialize(project, owner:)
    @project = project
    @owner = owner
  end

  def call
    copy = @owner.owned_projects.new(@project.attributes.slice(*COPIED_ATTRIBUTES))
    copy.phase = :concept
    copy.tags = @project.tags
    copy.save!
    copy
  end
end
