module Api
  class EventsController < ApplicationController
    include TagFilterable
    include TitleSearchable

    before_action :require_login, only: [ :create, :update, :destroy ]
    before_action :set_event, only: [ :show, :update, :destroy ]
    before_action :require_owner_or_admin, only: [ :update, :destroy ]

    def index
      # includes はN+1対策。1件ずつ関連を引きに行かせない(AGENTS.md §3-3)
      events = Event.active.includes(:tags, :owner, :flyer_info, :active_event_participations)
      events = filter_by_status(events)
      events = filter_by_tag(events)
      events = filter_by_title(events)
      events = sort_events(events)

      render json: { events: events.map { EventSerializer.new(_1, current_user: current_user).as_json } }
    end

    def show
      render json: EventSerializer.new(@event, current_user: current_user, detail: true).as_json
    end

    def create
      # owner は current_user から設定する。リクエストの owner_id を信用しない
      # (docs/api-spec.md §2)。event_params でも許可していない
      tags = resolve_tag_names(tag_names_param, category: :project_event)
      return render_error(:unprocessable_entity, "タグの指定が正しくありません") if tags.nil?

      event = current_user.owned_events.new(event_params)
      event.tags = tags

      if event.save
        render json: EventSerializer.new(event, current_user: current_user, detail: true).as_json,
               status: :created
      else
        render_error(:unprocessable_entity, event.errors.full_messages.join("、"))
      end
    end

    def update
      tags = resolve_tag_names(tag_names_param, category: :project_event)
      return render_error(:unprocessable_entity, "タグの指定が正しくありません") if tags.nil?

      # タグの割り当ては保存済みレコードに対して即座に中間テーブルへ書き込まれる。
      # 本体の更新が失敗したときにタグだけ変わった状態が残らないよう、まとめて巻き戻す
      updated = false
      ActiveRecord::Base.transaction do
        @event.tags = tags if tag_names_param
        updated = @event.update(event_params)
        raise ActiveRecord::Rollback unless updated
      end

      if updated
        render json: EventSerializer.new(@event, current_user: current_user, detail: true).as_json
      else
        render_error(:unprocessable_entity, @event.errors.full_messages.join("、"))
      end
    end

    def destroy
      # 論理削除。物理削除しない(docs/api-spec.md §2)
      @event.trashed!
      head :no_content
    end

    private

    # 既定は開催日の近い順(wireframe-member.html 画面② は日付順で描かれている)。
    # ?sort=spotlight のときだけ、ピン留めを先頭に注目スコア降順にする。
    # トップページの「注目イベント」枠(画面①)がこの順序を要求している。
    # 順序には使うが、スコアの数値そのものは返さない(画面 A2「一般ユーザーには見せない」)
    def sort_events(scope)
      return scope.order(starts_at: :asc) unless params[:sort] == "spotlight"

      scope.order(pinned: :desc, spotlight_score: :desc, starts_at: :asc)
    end

    # 既定は募集中のみ。終了イベントは表示しない
    # (wireframes/wireframe-member.html 画面② / docs/api-spec.md §2)。
    # 「過去の企画」セクションは MVP 対象外(AGENTS.md §10)。
    # 未知の値を渡されたら既定に戻す。エラーにしないのは、URLを手で編集された
    # だけで画面が壊れるのを避けるため。
    #
    # 募集中のときは開催日が過ぎたものも外す。status を completed に変え忘れた
    # 企画は必ず出るので、これが無いとトップと一覧に「あと-1日」が並ぶ。
    # 判定はモデルの upcoming に持たせ、サイネージと同じ基準にしている
    # (開催当日は23時まで)。
    # completed は終わったものを見に行く指定なので、日付では絞らない
    def filter_by_status(scope)
      status = params[:status]
      status = "recruiting" unless Event.statuses.key?(status)
      scope = scope.where(status: status)

      status == "recruiting" ? scope.upcoming : scope
    end

    # 絞り込みは ?tag_ids= で行い、URLで共有できる状態にする
    # (wireframes/wireframe-member.html 画面②)。
    #
    # 複数指定は OR。「Web開発 か ゲーム制作」を見たい人がいるため。
    # AND にすると、タグを足すほど結果が減って0件になりやすい。
    #
    # distinct が要る。2つのタグが付いたイベントは join で2行になる。
    # 空・不正な値は「絞り込まない」に倒す。URLを手で書き換えられても
    # エラーにせず全件を返す
    def filter_by_tag(scope)
      ids = parse_tag_ids(params[:tag_ids])
      return scope if ids.empty?

      scope.joins(:event_tags).where(event_tags: { tag_id: ids }).distinct
    end


    def set_event
      @event = Event.active
                    .includes(:tags, :owner, :flyer_info, active_event_participations: :user)
                    .find_by(id: params[:id])
      return if @event

      # 論理削除済みは 403 ではなく 404。存在を隠したいものは404を返す
      # (docs/api-spec.md §0)。403だと「消されたイベントがある」と分かってしまう
      render_error(:not_found, "イベントが見つかりません")
    end

    def require_owner_or_admin
      return if owner_or_admin?(@event)

      render_error(:forbidden, "この企画を編集する権限がありません")
    end

    # タグは名前で受け取る。まだ存在しないタグはIDを持てないため
    # (docs/spec-tags.md §3.7)。event_params で許可しないのは、tags が
    # 中間テーブル越しの関連で、update に混ぜられないため。
    # owner_id を許可しないのは、リクエストで他人を owner にできてしまうため
    def tag_names_param
      params.dig(:event, :tag_names)
    end

    def event_params
      params.require(:event).permit(
        :title, :description, :location, :starts_at, :capacity, :external_url,
        # サイネージでの一言(2026-12 追加。docs/api-spec.md §2)
        :signage_message
      )
    end
  end
end
