module Api
  # イベントのチラシの画像(docs/api-spec.md §2「イベントのチラシ」、
  # docs/features/spec-event-flyer-Claude.md)。
  #
  #   GET    /api/events/:event_id/flyer … 誰でも見られる(未ログインも)
  #   PUT    /api/events/:event_id/flyer … owner と管理者が載せる。本文は画像のバイト列
  #   DELETE /api/events/:event_id/flyer … owner と管理者が外す
  class EventFlyersController < ApplicationController
    before_action :require_login, only: [ :update, :destroy ]
    before_action :set_event
    before_action :require_owner_or_admin, only: [ :update, :destroy ]

    def show
      flyer = @event.flyer
      return render_error(:not_found, "チラシがありません") if flyer.nil?

      # URL に更新時刻の印(?v=)が付くので、載せ直せば URL が変わる。長くキャッシュさせてよい
      expires_in 1.year, public: true
      # 見分けた形式だけを名乗り、ブラウザに中身を推測させない
      response.headers["X-Content-Type-Options"] = "nosniff"
      send_data flyer.data, type: flyer.content_type, disposition: "inline"
    end

    def update
      # 送られた Content-Type は信じず、本文の先頭のバイトで見分ける(EventFlyer)
      bytes = request.raw_post.b
      if bytes.bytesize > EventFlyer::MAX_BYTE_SIZE
        return render_error(:content_too_large, "チラシは500KBまでです。画像を小さくしてください")
      end
      if EventFlyer.detect_content_type(bytes).nil?
        return render_error(:unsupported_media_type, "チラシは JPEG・PNG・WebP の画像にしてください")
      end

      EventFlyer.store!(@event, bytes)
      render_event
    end

    def destroy
      flyer = @event.flyer
      return render_error(:not_found, "チラシがありません") if flyer.nil?

      flyer.destroy!
      render_event
    end

    private

    # 論理削除したイベントのチラシは配らない(詳細と同じ扱い)
    def set_event
      @event = Event.active.find_by(id: params[:event_id])
      return if @event

      render_error(:not_found, "イベントが見つかりません")
    end

    def require_owner_or_admin
      return if owner_or_admin?(@event)

      render_error(:forbidden, "このイベントのチラシを変える権限がありません")
    end

    # 更新後の詳細を返し、画面がそのまま描き直せるようにする
    def render_event
      event = Event.active
                   .includes(:tags, :owner, :flyer_info, active_event_participations: :user)
                   .find(@event.id)
      render json: EventSerializer.new(event, current_user: current_user, detail: true).as_json
    end
  end
end
