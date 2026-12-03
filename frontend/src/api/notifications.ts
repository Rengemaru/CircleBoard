import { apiFetch } from "./client";
import type { UserCard } from "../types/event";
import type { ProjectPhase } from "../types/project";

// アプリ内通知(docs/api-spec.md「アプリ内通知」)。自分が判断すべきものだけが返る。
// 誰に何を見せるかはサーバーが決めているので、画面側で絞らない(AGENTS.md §3-2)。
//
// type で種類を分ける。段階1でプロジェクトの運営の4種類を足した
// (docs/api-spec.md §5.5、spec-project-phases-Claude.md §6)
type ProjectRef = { id: number; title: string };

export type NotificationItem =
  | {
      type: "project_withdrawal";
      id: number;
      project: ProjectRef;
      // 退会で null になりうる(ON DELETE SET NULL)
      user: UserCard | null;
      requested_at: string;
    }
  | { type: "project_next_step"; project: ProjectRef; phase: ProjectPhase; missing: string[] }
  | { type: "project_recruitment_check"; project: ProjectRef; recruiting_since: string }
  | { type: "project_end_date_passed"; project: ProjectRef; ends_on: string }
  | {
      type: "project_owner_transfer";
      project: ProjectRef;
      requested_at: string;
      owner: UserCard | null;
    };

export async function fetchNotifications(): Promise<NotificationItem[]> {
  const data = await apiFetch<{ items: NotificationItem[] }>("/api/notifications");
  return data.items;
}
