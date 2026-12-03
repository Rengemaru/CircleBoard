import { apiFetch } from "./client";
import type {
  ProjectPhase,
  ProjectRequirement,
  ProjectRole,
  ProjectSummary,
  RequirementPriority,
} from "../types/project";

// 絞り込みはクエリパラメータで行い、URLで共有できる状態にする
// (wireframes/wireframe-member.html 画面④)。
// 既定(引数なし)は「終了以外を 募集中 → 進行中 の順」でサーバーが返す
// 脱退は申請制。抜けるのは owner が承認してから
// (docs/api-spec.md「プロジェクトの脱退」)
export async function requestWithdrawal(projectId: number): Promise<void> {
  await apiFetch<void>(`/api/projects/${projectId}/withdrawal`, { method: "POST" });
}

export async function cancelWithdrawalRequest(projectId: number): Promise<void> {
  await apiFetch<void>(`/api/projects/${projectId}/withdrawal`, { method: "DELETE" });
}

export async function approveWithdrawal(projectId: number, id: number): Promise<void> {
  await apiFetch<void>(`/api/projects/${projectId}/withdrawals/${id}`, { method: "PUT" });
}

export async function rejectWithdrawal(projectId: number, id: number): Promise<void> {
  await apiFetch<void>(`/api/projects/${projectId}/withdrawals/${id}`, { method: "DELETE" });
}

export async function fetchProjects(
  // tagIds の複数指定は OR。空配列は「絞り込まない」。
  // q は企画名の部分一致。空文字は「絞り込まない」
  // phase はカンマ区切りで送る。構想(concept)は自分が進行役のものだけが返る
  options: {
    status?: "recruiting" | "in_progress";
    phase?: ProjectPhase[];
    tagIds?: number[];
    q?: string;
  } = {},
): Promise<ProjectSummary[]> {
  const params = new URLSearchParams();
  if (options.status !== undefined) params.set("status", options.status);
  if (options.phase !== undefined && options.phase.length > 0) {
    params.set("phase", options.phase.join(","));
  }
  if (options.tagIds !== undefined && options.tagIds.length > 0) {
    params.set("tag_ids", options.tagIds.join(","));
  }

  if (options.q !== undefined && options.q.trim() !== "") params.set("q", options.q.trim());

  const query = params.toString();
  const data = await apiFetch<{ projects: ProjectSummary[] }>(
    query === "" ? "/api/projects" : `/api/projects?${query}`,
  );
  return data.projects;
}

// ---- フェーズと運営の操作(docs/api-spec.md §3「フェーズと運営の操作」) ----
// どれも成功すると更新後のプロジェクトの詳細が返るので、画面はそれで描き直す。
// 権限(進行役・副進行役・管理者)はサーバーが見る。画面でボタンを隠すのは表示の話

// フォームの列。PATCH /api/projects/:id で直せるもの
export type ProjectFormInput = Partial<
  Pick<
    ProjectSummary,
    | "title"
    | "goal"
    | "description"
    | "ends_on"
    | "weekly_hours"
    | "contact_method"
    | "meeting_schedule"
    | "activity_schedule"
    | "recruiting_roles"
    | "capacity"
    | "task_location"
    | "retrospective"
    | "deliverable_url"
  >
>;

export async function updateProject(id: number, input: ProjectFormInput): Promise<ProjectSummary> {
  return apiFetch<ProjectSummary>(`/api/projects/${id}`, {
    method: "PATCH",
    body: JSON.stringify({ project: input }),
  });
}

// 隣のフェーズだけ受け付ける。足りない項目があると ApiError の missing に入る
export async function changePhase(id: number, phase: ProjectPhase): Promise<ProjectSummary> {
  return apiFetch<ProjectSummary>(`/api/projects/${id}/phase`, {
    method: "PUT",
    body: JSON.stringify({ phase }),
  });
}

// 始める・追加募集・「まだ募集しますか？」への「続ける」は、どれもこれ
export async function openRecruitment(id: number): Promise<ProjectSummary> {
  return apiFetch<ProjectSummary>(`/api/projects/${id}/recruitment`, { method: "POST" });
}

export async function closeRecruitment(id: number): Promise<ProjectSummary> {
  return apiFetch<ProjectSummary>(`/api/projects/${id}/recruitment`, { method: "DELETE" });
}

export async function changeRole(
  id: number,
  participationId: number,
  role: ProjectRole,
): Promise<ProjectSummary> {
  return apiFetch<ProjectSummary>(`/api/projects/${id}/participations/${participationId}`, {
    method: "PATCH",
    body: JSON.stringify({ role }),
  });
}

// 頼む(進行役)・受ける(副進行役)・取り消す/断る(どちらも)
export async function requestOwnerTransfer(id: number): Promise<ProjectSummary> {
  return apiFetch<ProjectSummary>(`/api/projects/${id}/owner_transfer`, { method: "POST" });
}

export async function acceptOwnerTransfer(id: number): Promise<ProjectSummary> {
  return apiFetch<ProjectSummary>(`/api/projects/${id}/owner_transfer`, { method: "PUT" });
}

export async function cancelOwnerTransfer(id: number): Promise<ProjectSummary> {
  return apiFetch<ProjectSummary>(`/api/projects/${id}/owner_transfer`, { method: "DELETE" });
}

export async function addRequirement(
  id: number,
  input: { body: string; priority?: RequirementPriority },
): Promise<ProjectRequirement> {
  return apiFetch<ProjectRequirement>(`/api/projects/${id}/requirements`, {
    method: "POST",
    body: JSON.stringify(input),
  });
}

export async function updateRequirement(
  id: number,
  requirementId: number,
  input: Partial<Pick<ProjectRequirement, "body" | "priority" | "position" | "shelved">>,
): Promise<ProjectSummary> {
  return apiFetch<ProjectSummary>(`/api/projects/${id}/requirements/${requirementId}`, {
    method: "PATCH",
    body: JSON.stringify(input),
  });
}

// 新しいプロジェクト(構想)の詳細が返る
export async function duplicateProject(id: number): Promise<ProjectSummary> {
  return apiFetch<ProjectSummary>(`/api/projects/${id}/duplication`, { method: "POST" });
}
