module Api
  class SignagesController < ApplicationController
    before_action :require_signage_token

    # サイネージはトークン認証で、current_user は存在しない(api-spec.md §0)。
    # 通常は signed_in? が false なので素通りするが、**管理者が自分の
    # ブラウザで開くと current_user が居る。** 初期パスワードのままの
    # 管理者が確認しようとした瞬間に部室のディスプレイと同じ画面が
    # 止まるので、明示的に外す(Issue #288)
    skip_before_action :require_password_change_done

    # GET /api/signage?token=xxx
    #
    # サイネージ画面が必要とするデータを1リクエストで返す(docs/api-spec.md §5)。
    # 60秒ごとに叩かれるため、リクエスト数を最小化する。
    def show
      render json: {
        spotlight_events: spotlight_events.map { EventSerializer.new(_1, signage: true).as_json },
        projects: projects.map { ProjectSerializer.new(_1, signage: true).as_json }
      }
    end

    private

    # サイネージは「トークン認証は通っているが current_user は nil」という状態
    # (docs/api-spec.md §0)。ここを混同すると事故る。
    # current_user を設定しないので、シリアライザ側で owner が自動的に落ちる
    def require_signage_token
      return if SignageToken.valid.exists?(token: params[:token])

      # 401 ではなく 404。トークンの存在有無を推測させないため(§0)
      render_error(:not_found, "見つかりません")
    end

    SPOTLIGHT_EVENTS_LIMIT = 4
    PROJECTS_LIMIT = 6

    # ピン留めが常に先頭 → 残りは spotlight_score 降順。
    # 除外条件(過去 / completed / trashed)は spotlight_targets が持っている
    def spotlight_events
      Event.spotlight_targets
           .includes(:tags, :flyer_info)
           .order(pinned: :desc, spotlight_score: :desc, starts_at: :asc)
           .limit(SPOTLIGHT_EVENTS_LIMIT)
    end

    # 募集 → 立ち上げ → 計画 → 実行 の順。構想と完了は出さない
    # (spec-project-phases-Claude.md §7。新しいサイネージは段階4で作る)。
    # プロジェクトに注目スコアは使わない。開催日が無く締切感が存在しないため、
    # スコアの主成分(開催間近ボーナス)が機能しない(wireframe-signage.html)
    def projects
      Project.active
             .where(phase: %i[recruiting kickoff planning executing])
             .includes(:tags, :active_project_participations)
             .order(:phase, :created_at)
             .limit(PROJECTS_LIMIT)
    end
  end
end
