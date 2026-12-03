class ProjectParticipation < ApplicationRecord
  # 役割(spec-v2.2.md §2.6)。進行役は projects.owner_id で、ここには出てこない。
  # 副進行役が1人までなのは DB の部分ユニークインデックスが保証する
  enum :role, { member: 0, core: 1, sub_leader: 2 }, prefix: true

  belongs_to :project, optional: true
  belongs_to :user, optional: true

  # 脱退は申請制(spec-v2.2.md §2.6。オーナー決定 2026-09-12)。
  #
  # プロジェクトは継続的に成果物を作る活動で、抜けられると owner が引き継ぎを
  # 考える必要がある。黙って消えると気づけないので、イベントの参加キャンセルと
  # 同じ「1クリックで抜ける」にはしない。
  #
  #   参加中       … 両方 nil
  #   脱退を申請中 … withdrawal_requested_at だけ時刻
  #   脱退済み     … 両方に時刻
  scope :active, -> { where(cancelled_at: nil) }
  scope :withdrawal_requested, -> { active.where.not(withdrawal_requested_at: nil) }

  def cancelled? = cancelled_at.present?
  def withdrawal_requested? = !cancelled? && withdrawal_requested_at.present?

  def request_withdrawal!
    update!(withdrawal_requested_at: Time.current)
  end

  # 取り下げ(本人)と却下(owner)は同じ結果になる。申請していない状態に戻す
  def cancel_withdrawal_request!
    update!(withdrawal_requested_at: nil)
  end

  # 行は消さない。参加していた事実を残す(events.cancelled_at と同じ)
  def approve_withdrawal!
    transaction do
      update!(cancelled_at: Time.current)
      # 頼んでいた相手(副進行役)が抜けたら、引き継ぎの頼みは取り消す
      # (spec-project-phases-Claude.md §3.1)
      project&.update!(owner_transfer_requested_at: nil) if role_sub_leader?
    end
  end
end
