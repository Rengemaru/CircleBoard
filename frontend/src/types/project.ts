import type { Tag, UserCard } from "./event";

// 脱退の申請(docs/api-spec.md「プロジェクトの脱退」)。
// user は退会で null になりうる(ON DELETE SET NULL)
export type WithdrawalRequest = {
  id: number;
  user: UserCard | null;
};

// 6つのフェーズ(docs/features/spec-project-phases-Claude.md §1)。並びはフェーズの番号順
export const PROJECT_PHASES = [
  "concept",
  "recruiting",
  "kickoff",
  "planning",
  "executing",
  "done",
] as const;
export type ProjectPhase = (typeof PROJECT_PHASES)[number];

// 参加者の役割。進行役(owner)は参加の行を持たないので、ここには出てこない
export type ProjectRole = "member" | "core" | "sub_leader";

// 参加者1人分。役割を変える API(PATCH .../participations/:id)が participation_id を指す
export type ProjectParticipant = UserCard & {
  participation_id: number;
  role: ProjectRole;
};

// 要件(「〜できる」の1行。spec-v2.2.md §2.9)
export type RequirementPriority = "must" | "nice_to_have" | "not_this_time";
export type ProjectRequirement = {
  id: number;
  body: string;
  priority: RequirementPriority;
  position: number;
  shelved: boolean;
};

export type RecruitmentCloseReason = "manual" | "capacity" | "kickoff";

// docs/api-spec.md §3。プロジェクトは一覧・詳細ともログイン必須なので、
// owner と participants は常に返る（未ログインではレスポンス自体が401）。
export type ProjectSummary = {
  id: number;
  title: string;
  description: string;
  activity_schedule: string | null;
  meeting_schedule: string | null;
  capacity: number | null;
  participants_count: number;
  // フロントが phase に切り替わったら、サーバーと一緒に消す
  status: "recruiting" | "in_progress" | "completed";
  phase: ProjectPhase;
  // 今のフェーズを出るのに足りない項目の名前(例 "sub_leader")
  missing: string[];
  // 募集中か。立ち上げ以降で true なら追加募集(メンバー募集)
  recruiting: boolean;
  recruitment_closed: { at: string; reason: RecruitmentCloseReason } | null;
  // フェーズのフォームの列。未入力は null
  goal: string | null;
  ends_on: string | null;
  weekly_hours: number | null;
  contact_method: string | null;
  recruiting_roles: string | null;
  task_location: "circleboard" | "github" | null;
  retrospective: string | null;
  deliverable_url: string | null;
  completed_at: string | null;
  tags: Tag[];
  requirements: ProjectRequirement[];
  owner?: UserCard | null;
  sub_leader?: UserCard | null;
  current_user_role?: "owner" | ProjectRole | null;
  // 進行役と副進行役にだけ返る。**キーごと落ちる**
  owner_transfer_requested?: boolean;
  // 自分が脱退を申請しているか。未ログインには詳細自体が返らない
  current_user_withdrawal_requested?: boolean;
  // 進行役・副進行役・管理者にだけ返る。**キーごと落ちる**ので undefined と空配列を区別する
  withdrawal_requests?: WithdrawalRequest[];
  participants?: ProjectParticipant[];
  current_user_joined?: boolean;
};
