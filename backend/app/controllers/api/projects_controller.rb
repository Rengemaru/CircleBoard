module Api
  class ProjectsController < ApplicationController
    include TagFilterable
    include TitleSearchable

    # イベントと違い、一覧・詳細もログイン必須(docs/api-spec.md §3)。
    # プロジェクトは継続的に成果物を作る活動で、参加者や進行状況が
    # 部外者に見える必要がないため
    before_action :require_login
    before_action :set_project, only: [ :show, :update, :destroy ]
    before_action :require_project_leader_or_admin, only: [ :update, :destroy ]
    before_action :reject_github_task_location, only: [ :create, :update ]

    def index
      # includes はN+1対策。1件ずつ関連を引きに行かせない(AGENTS.md §3-3)
      projects = Project.active.visible_to(current_user)
                        .includes(:tags, :owner, :requirements, active_project_participations: :user)
      projects = filter_by_phase_or_status(projects)
      projects = filter_by_tag(projects)
      projects = filter_by_title(projects)
      projects = sort_projects(projects)

      render json: { projects: projects.map { ProjectSerializer.new(_1, current_user: current_user).as_json } }
    end

    def show
      render json: ProjectSerializer.new(@project, current_user: current_user).as_json
    end

    def create
      # owner は current_user から設定する。リクエストの owner_id を信用しない
      tags = resolve_tag_names(tag_names_param, category: :project_event)
      return render_error(:unprocessable_entity, "タグの指定が正しくありません") if tags.nil?

      # 作成は必ず構想(下書き)で作る(docs/api-spec.md §3)。フェーズは PUT /phase で動かすので、
      # ここでは status も受け取らない
      project = current_user.owned_projects.new(project_params.except(:status))
      project.phase = :concept
      project.tags = tags

      if project.save
        render json: ProjectSerializer.new(project, current_user: current_user).as_json, status: :created
      else
        render_error(:unprocessable_entity, project.errors.full_messages.join("、"))
      end
    end

    def update
      tags = resolve_tag_names(tag_names_param, category: :project_event)
      return render_error(:unprocessable_entity, "タグの指定が正しくありません") if tags.nil?

      # タグの割り当ては保存済みレコードに対して即座に中間テーブルへ書き込まれる。
      # 本体の更新が失敗したときにタグだけ変わった状態が残らないよう、まとめて巻き戻す
      updated = false
      ActiveRecord::Base.transaction do
        @project.tags = tags if tag_names_param
        updated = @project.update(project_params)
        raise ActiveRecord::Rollback unless updated
      end

      if updated
        render json: ProjectSerializer.new(@project, current_user: current_user).as_json
      else
        render_error(:unprocessable_entity, @project.errors.full_messages.join("、"))
      end
    end

    def destroy
      @project.trashed!
      head :no_content
    end

    private

    # ?phase= があればそれで絞る(カンマ区切りで複数。docs/api-spec.md §3)。
    # 無ければ今までどおり ?status= で絞る。画面が phase に切り替わったら
    # status の側を消す(spec-project-phases-Claude.md §10 の 11)。
    #
    # **status で絞るときも構想は出さない。** 構想は進行役の下書きで、
    # 自分の下書きを見たいときは ?phase=concept で取る
    def filter_by_phase_or_status(scope)
      phases = params[:phase].to_s.split(",") & Project.phases.keys
      return scope.where(phase: phases) if phases.any?

      filter_by_status(scope).where.not(phase: :concept)
    end

    # 既定は終了以外。進行中も一覧に出すのは、途中参加できる設計のため
    # (wireframes/wireframe-member.html 画面④)。
    # 未知の値を渡されたら既定に戻す。エラーにしないのは、URLを手で編集された
    # だけで画面が壊れるのを避けるため(イベント側と同じ扱い)
    def filter_by_status(scope)
      status = params[:status]
      return scope.where.not(status: :completed) unless Project.statuses.key?(status)

      scope.where(status: status)
    end

    # 絞り込みは ?tag_ids= で行い、URLで共有できる状態にする
    # (wireframes/wireframe-member.html 画面④)。
    #
    # 複数指定は OR。「Web開発 か ゲーム制作」を見たい人がいるため。
    # AND にすると、タグを足すほど結果が減って0件になりやすい。
    #
    # distinct が要る。2つのタグが付いたプロジェクトは join で2行になる。
    # 空・不正な値は「絞り込まない」に倒す。URLを手で書き換えられても
    # エラーにせず全件を返す
    def filter_by_tag(scope)
      ids = parse_tag_ids(params[:tag_ids])
      return scope if ids.empty?

      scope.joins(:project_tags).where(project_tags: { tag_id: ids }).distinct
    end


    # 募集中 → 進行中 の順(画面④)。enum の整数(0:recruiting 1:in_progress
    # 2:completed)がそのままこの順序なので、status で並べるだけでよい。
    # イベントと違い注目スコアは使わない。プロジェクトには開催日が無く、
    # 締切感が存在しないため(wireframe-signage.html)
    def sort_projects(scope)
      scope.order(status: :asc, id: :asc)
    end

    def set_project
      @project = Project.active.visible_to(current_user)
                        .includes(:tags, :owner, :requirements, active_project_participations: :user)
                        .find_by(id: params[:id])
      return if @project

      render_error(:not_found, "プロジェクトが見つかりません")
    end

    # GitHub 連携は段階6で作る。それまでは置き場所に GitHub を選べない
    # (spec-v2.2.md §2.3。決定事項 §10、オーナー回答 2026-12-03)
    def reject_github_task_location
      return unless params.dig(:project, :task_location) == "github"

      render_error(:unprocessable_entity, "GitHub との連携はまだ使えません。CircleBoard を選んでください")
    end

    def require_project_leader_or_admin
      return if project_leader_or_admin?(@project)

      render_error(:forbidden, "この企画を編集する権限がありません")
    end

    # status を許可しているのは、募集中 → 進行中 → 完了 の遷移が
    # 編集以外に手段が無いため(docs/api-spec.md §3 は3値と定めている)。
    # タグは名前で受け取る。まだ存在しないタグはIDを持てないため
    # (docs/spec-tags.md §3.7)。owner_id は許可しない
    def tag_names_param
      params.dig(:project, :tag_names)
    end

    def project_params
      params.require(:project).permit(
        :title, :description, :activity_schedule, :meeting_schedule, :capacity, :status,
        # フェーズのフォームの列(2026-12 追加。docs/api-spec.md §3)
        :goal, :ends_on, :weekly_hours, :contact_method, :recruiting_roles,
        :task_location, :retrospective, :deliverable_url
      )
    end
  end
end
