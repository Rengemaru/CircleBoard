import { useState } from "react";
import { Select, Text } from "smarthr-ui";
import { Note } from "./ui/Note";
import { Panel } from "./ui/Panel";
import { UserCard } from "./UserCard";
import { changeRole } from "../api/projects";
import type { ProjectRole, ProjectSummary } from "../types/project";

// メンバーの一覧と役割(docs/features/spec-project-phases-Claude.md §3)。
//
// 運営する人(進行役・副進行役・管理者)には、役割を選ぶ欄を出す。
// **副進行役を決める・外すのは進行役と管理者だけ**(spec-v2.2.md §4.1)なので、
// 副進行役が開いたときは「副進行役」の選択肢と、副進行役の行の欄を出さない。
// 権限はサーバーが見る。ここで隠すのは押しても 403 になるものを出さないため
type Props = {
  project: ProjectSummary;
  canManage: boolean;
  // 進行役か管理者。副進行役を決められる
  canAppointSubLeader: boolean;
  onChanged: (project: ProjectSummary, message: string) => void;
};

const ROLE_LABEL: Record<ProjectRole, string> = {
  member: "メンバー",
  core: "コア",
  sub_leader: "副進行役",
};

export function ProjectMembersPanel({ project, canManage, canAppointSubLeader, onChanged }: Props) {
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState<string | null>(null);
  const participants = project.participants ?? [];

  async function change(participationId: number, name: string, role: ProjectRole) {
    setBusy(true);
    setError(null);
    try {
      onChanged(
        await changeRole(project.id, participationId, role),
        `${name}さんを${ROLE_LABEL[role]}にしました。`,
      );
    } catch (e: unknown) {
      setError(e instanceof Error ? e.message : "役割を変えられませんでした");
    } finally {
      setBusy(false);
    }
  }

  const roleOptions = (Object.keys(ROLE_LABEL) as ProjectRole[])
    .filter((role) => role !== "sub_leader" || canAppointSubLeader)
    .map((role) => ({ label: ROLE_LABEL[role], value: role }));

  return (
    <Panel
      title={`メンバー ${project.participants_count}${
        project.capacity !== null ? ` / ${project.capacity}` : ""
      }名`}
    >
      {error !== null && <Note tone="danger">{error}</Note>}

      {participants.length === 0 ? (
        <p className="text-[13px] text-gray-500">まだメンバーがいません。</p>
      ) : (
        <ul className="divide-y divide-gray-200">
          {participants.map((p) => {
            // 副進行役の行は、副進行役を決められる人にだけ変えさせる
            const editable = canManage && (p.role !== "sub_leader" || canAppointSubLeader);
            return (
              <li key={p.participation_id} className="flex flex-wrap items-center gap-3 py-2">
                <span className="grow">
                  <UserCard user={p} />
                </span>
                {editable ? (
                  <Select
                    aria-label={`${p.name}さんの役割`}
                    value={p.role}
                    options={roleOptions}
                    disabled={busy}
                    onChangeValue={(role) => change(p.participation_id, p.name, role)}
                  />
                ) : (
                  <Text size="S" color="TEXT_GREY">
                    {ROLE_LABEL[p.role]}
                  </Text>
                )}
              </li>
            );
          })}
        </ul>
      )}

      {canManage && (
        <Text size="S" color="TEXT_GREY" as="p" className="mt-2">
          コアは「止まると困る仕事を持つ人」の目印です。権限はメンバーと同じです。
          立ち上げを終えるには、進行役を含めてコア（副進行役を含む）が2人以上要ります。
        </Text>
      )}
    </Panel>
  );
}
