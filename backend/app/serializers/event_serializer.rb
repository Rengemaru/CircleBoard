# 仕様書 §4.2 のコードを土台にした素のRubyクラス。gemは使わない。
#
# このクラスが「誰に何を見せるか」の唯一の判断場所。一覧APIも詳細APIも
# サイネージもこのクラスを通す(AGENTS.md §3-2)。片方だけ塞いで漏れる事故を
# 構造的に起こせなくするため、詳細用に別クラスを作らず detail: で切り替える。
#
#   base                … 常に返す
#   owner               … ログイン時のみ(一覧・詳細とも)
#   current_user_joined … ログイン時のみ(一覧・詳細とも)
#   participants        … ログイン時 かつ detail: true のときのみ
class EventSerializer
  def initialize(event, current_user: nil, detail: false, signage: false)
    @event = event
    @current_user = current_user
    @detail = detail
    @signage = signage
  end

  def as_json
    # サイネージは返すキーの集合が違う(docs/api-spec.md §5)。
    # days_until / pinned / detail_url を足し、capacity や status は載せない。
    # 別クラスにせずここに置いているのは、owner の出し分けを2箇所で
    # 管理しないため(AGENTS.md §3-2、instructions.md T3-4)
    return signage_json if @signage

    base = {
      id: @event.id,
      title: @event.title,
      description: @event.description,
      location: @event.location,
      starts_at: @event.starts_at.iso8601,
      capacity: @event.capacity,
      # active_event_participations は includes 済みなので追加SQLが飛ばない。
      # ここを event_participations.active.size にすると N+1 になる(Event モデル参照)
      participants_count: @event.active_event_participations.size,
      status: @event.status,
      # トップページの📌バッジに使う。サイネージでも公開している情報なので
      # 未ログインでも返す。一方 spotlight_score は返さない
      # (wireframes/wireframe-admin.html A2「一般ユーザーには見せない」)
      pinned: @event.pinned,
      external_url: @event.external_url,
      tags: @event.tags.map { TagSerializer.new(_1).as_json },
      # チラシとサイネージでの一言(2026-12 追加。docs/features/spec-event-flyer-Claude.md)
      flyer_url: flyer_url,
      signage_message: @event.signage_message
    }

    # 未ログインならここで返す。owner キーごと存在しない
    return base unless signed_in?

    # current_user_joined は一覧でも返す。マイページの「参加中の企画」が
    # 必要とするため(Issue #165)。ProjectSerializer は元から一覧で返して
    # いるので、これで2つのレスポンスの形が揃う。
    # 参加者の一覧(participants)は詳細だけのまま。名前の並びは
    # 一覧の1行に入れるものではない
    with_owner = base.merge(
      owner: @event.owner && UserCardSerializer.new(@event.owner).as_json,
      current_user_joined: current_user_joined?
    )
    return with_owner unless @detail

    with_owner.merge(participants: participants)
  end

  private

  # サイネージは「トークン認証は通っているが current_user は nil」の状態で呼ばれる。
  # owner も participants もそもそも組み立てないので、漏れようがない
  def signage_json
    {
      id: @event.id,
      title: @event.title,
      starts_at: @event.starts_at.iso8601,
      days_until: (@event.starts_at.to_date - Date.current).to_i,
      location: @event.location,
      description: @event.description,
      tags: @event.tags.map { TagSerializer.new(_1).as_json },
      pinned: @event.pinned,
      detail_url: SignageUrl.for("events", @event.id),
      flyer_url: flyer_url,
      signage_message: @event.signage_message
    }
  end

  # 画像の URL。更新時刻の印(?v=)を付け、載せ直したらブラウザが取り直すようにする。
  # flyer_info は本体を読まない関連(Event#flyer_info)。呼び出し側で includes しておく
  def flyer_url
    info = @event.flyer_info
    info && "/api/events/#{@event.id}/flyer?v=#{info.updated_at.to_i}"
  end

  def signed_in? = @current_user.present?

  # キャンセル済みは含めない。user は退会で nil になりうる(ON DELETE SET NULL)
  def participants
    @event.active_event_participations.filter_map do |participation|
      participation.user && UserCardSerializer.new(participation.user).as_json
    end
  end

  # 読み込み済みの配列から数えるので追加SQLが飛ばない
  def current_user_joined?
    @event.active_event_participations.any? { |p| p.user_id == @current_user.id }
  end
end
