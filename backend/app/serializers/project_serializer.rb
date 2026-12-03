# 素のRubyクラス。gemは使わない(AGENTS.md §4)。
#
# プロジェクトはイベントと違い、一覧・詳細ともログイン必須(docs/api-spec.md §3)。
# そのため owner は常に返る。それでも EventSerializer と同じく
# current_user を受け取る形にしてあるのは、出し分けが必要になったときに
# ここ1箇所だけを見ればよい状態を保つため(AGENTS.md §3-2)。
#
class ProjectSerializer
  def initialize(project, current_user: nil, signage: false)
    @project = project
    @current_user = current_user
    @signage = signage
  end

  def as_json
    return signage_json if @signage

    base = {
      id: @project.id,
      title: @project.title,
      description: @project.description,
      activity_schedule: @project.activity_schedule,
      meeting_schedule: @project.meeting_schedule,
      capacity: @project.capacity,
      # フェーズのフォームの列(2026-12 追加。docs/api-spec.md §3)。未入力は null
      goal: @project.goal,
      ends_on: @project.ends_on&.iso8601,
      weekly_hours: @project.weekly_hours,
      contact_method: @project.contact_method,
      recruiting_roles: @project.recruiting_roles,
      task_location: @project.task_location,
      retrospective: @project.retrospective,
      deliverable_url: @project.deliverable_url,
      completed_at: @project.completed_at&.iso8601,
      # 脱退した人は外す(2026-09-12 追加。仕様書 §2.6)
      participants_count: @project.active_project_participations.size,
      status: @project.status,
      # 2026-12 追加(docs/api-spec.md §3)。status はフロントが phase に切り替わったら消す
      phase: @project.phase,
      # 今のフェーズを出るのに足りない項目。画面の「次にやること」に使う
      missing: @project.missing_to_advance,
      # 募集中か。フェーズ2〜4で true なら追加募集(メンバー募集)
      recruiting: @project.recruitment_open?,
      # 最後に閉じたとき。画面に「定員に達したので閉じました」などと出す
      recruitment_closed: recruitment_closed_json,
      tags: @project.tags.map { TagSerializer.new(_1).as_json },
      # 見送りも返す。画面が一覧の下にまとめ、戻せるようにする(spec-project-phases-Claude.md §4)
      requirements: @project.requirements.map { ProjectRequirementSerializer.new(_1).as_json }
    }

    # current_user が nil なら owner と参加者一覧を落とす。
    # 通常のAPIはログイン必須なので nil にならないが、サイネージが
    # current_user: nil で通る(docs/api-spec.md §5)。
    # EventSerializer と同じ形にしておくことで、サイネージ専用の
    # シリアライザを作らずに済む(AGENTS.md §3-2)
    return base unless signed_in?

    base.merge(
      owner: @project.owner && UserCardSerializer.new(@project.owner).as_json,
      participants: participants,
      current_user_joined: current_user_joined?,
      # 自分が脱退を申請しているか。画面が「申請する」と「取り下げる」を
      # 出し分けるのに要る
      current_user_withdrawal_requested: current_user_withdrawal_requested?,
      sub_leader: sub_leader_json,
      current_user_role: current_user_role
    ).merge(withdrawal_requests_json).merge(owner_transfer_json)
  end

  private

  def recruitment_closed_json
    return nil if @project.recruitment_closed_at.nil?

    { at: @project.recruitment_closed_at.iso8601, reason: @project.recruitment_close_reason }
  end

  # 返すキーの集合は docs/api-spec.md §5 に合わせる。
  # description や activity_schedule は載せない（サイネージの枠に入らない）
  def signage_json
    {
      id: @project.id,
      title: @project.title,
      # 段階4で新しいサイネージを作るまでは、今の契約(api-spec.md §5)の status の
      # 値で返す。募集を recruiting、立ち上げ〜実行を in_progress とする
      status: @project.phase_recruiting? ? "recruiting" : "in_progress",
      participants_count: @project.active_project_participations.size,
      capacity: @project.capacity,
      meeting_schedule: @project.meeting_schedule,
      tags: @project.tags.map { TagSerializer.new(_1).as_json },
      detail_url: SignageUrl.for("projects", @project.id)
    }
  end

  def signed_in? = @current_user.present?

  # 捌けるのは進行役・副進行役・管理者だけなので、それ以外には**キーごと返さない**。
  # 「誰が抜けたがっているか」は他の参加者に見せる情報ではない(AGENTS.md §3-2)
  def withdrawal_requests_json
    return {} unless leader_or_admin?

    { withdrawal_requests: withdrawal_requests }
  end

  # ApplicationController#project_leader_or_admin? と同じ判定
  def leader_or_admin?
    return false if @current_user.nil?

    @current_user.admin? || @project.owner_id == @current_user.id || sub_leader?
  end

  def sub_leader_json
    user = @project.sub_leader_participation&.user
    user && UserCardSerializer.new(user).as_json
  end

  def sub_leader?
    @current_user.present? && @project.sub_leader_participation&.user_id == @current_user.id
  end

  # 読み込み済みの配列から絞るので追加SQLが飛ばない
  def withdrawal_requests
    @project.active_project_participations.filter_map do |participation|
      next unless participation.withdrawal_requested?

      {
        id: participation.id,
        user: participation.user && UserCardSerializer.new(participation.user).as_json
      }
    end
  end

  def current_user_withdrawal_requested?
    return false if @current_user.nil?

    @project.active_project_participations.any? do |participation|
      participation.user_id == @current_user.id && participation.withdrawal_requested?
    end
  end

  # user は退会で nil になりうる(ON DELETE SET NULL)
  # participation_id は役割を変える API(PATCH .../participations/:id)が指すのに要る
  def participants
    @project.active_project_participations.filter_map do |participation|
      next unless participation.user

      UserCardSerializer.new(participation.user).as_json
                        .merge(participation_id: participation.id, role: participation.role)
    end
  end

  # 画面が出すボタンを決めるのに使う。進行役は参加の行を持たないので owner で判定する
  def current_user_role
    return "owner" if @project.owner_id == @current_user.id

    @project.active_project_participations.find { _1.user_id == @current_user.id }&.role
  end

  # 頼んでいるかは、進行役と副進行役にだけ返す(ほかの人にはキーごと返さない)
  def owner_transfer_json
    return {} unless @project.owner_id == @current_user.id || sub_leader?

    { owner_transfer_requested: @project.owner_transfer_requested_at.present? }
  end

  # 読み込み済みの配列から数えるので追加SQLが飛ばない
  def current_user_joined?
    return false if @current_user.nil?

    @project.active_project_participations.any? { |p| p.user_id == @current_user.id }
  end
end
