import { useState } from "react";
import { Text } from "smarthr-ui";
import { Button } from "./ui/Button";
import { Note } from "./ui/Note";
import { Panel } from "./ui/Panel";
import { acceptOwnerTransfer, cancelOwnerTransfer, requestOwnerTransfer } from "../api/projects";
import type { ProjectSummary } from "../types/project";

// 進行役の引き継ぎ(docs/features/spec-project-phases-Claude.md §3.1)。
//
// 本人どうしの合意で行う。進行役が頼み、副進行役が受ける。
// 受けると役割が入れ替わり、元の進行役は副進行役になる。
// 進行役と副進行役にしか出さない(サーバーも owner_transfer_requested をその2人にだけ返す)
type Props = {
  project: ProjectSummary;
  onChanged: (project: ProjectSummary, message: string) => void;
};

export function OwnerTransferPanel({ project, onChanged }: Props) {
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState<string | null>(null);

  // キーが無ければ、進行役でも副進行役でもない
  if (project.owner_transfer_requested === undefined) return null;

  const role = project.current_user_role;
  const requested = project.owner_transfer_requested;
  const subLeader = project.sub_leader;

  async function run(action: () => Promise<ProjectSummary>, message: string) {
    setBusy(true);
    setError(null);
    try {
      onChanged(await action(), message);
    } catch (e: unknown) {
      setError(e instanceof Error ? e.message : "操作に失敗しました");
    } finally {
      setBusy(false);
    }
  }

  if (role === "owner") {
    return (
      <Panel title="進行役の引き継ぎ">
        {error !== null && <Note tone="danger">{error}</Note>}
        {subLeader === null || subLeader === undefined ? (
          <Text size="S" color="TEXT_GREY" as="p">
            引き継ぐには、先にメンバーの中から副進行役を決めてください。
          </Text>
        ) : requested ? (
          <div className="flex flex-wrap items-center gap-3">
            <Text size="S" as="p" className="grow">
              {subLeader.name}
              さんに引き継ぎを頼んでいます。受けてもらうと、あなたは副進行役になります。
            </Text>
            <Button
              variant="ghost"
              size="sm"
              disabled={busy}
              onClick={() =>
                run(() => cancelOwnerTransfer(project.id), "引き継ぎの頼みを取り消しました。")
              }
            >
              頼みを取り消す
            </Button>
          </div>
        ) : (
          <div className="flex flex-wrap items-center gap-3">
            <Text size="S" as="p" className="grow">
              就活などで続けられないときは、副進行役の{subLeader.name}さんに進行役を引き継げます。
            </Text>
            <Button
              variant="default"
              size="sm"
              disabled={busy}
              onClick={() =>
                run(
                  () => requestOwnerTransfer(project.id),
                  `${subLeader.name}さんに引き継ぎを頼みました。`,
                )
              }
            >
              引き継ぎを頼む
            </Button>
          </div>
        )}
      </Panel>
    );
  }

  // 副進行役。頼まれているときだけ出す
  if (!requested) return null;

  return (
    <Panel title="進行役の引き継ぎを頼まれています">
      {error !== null && <Note tone="danger">{error}</Note>}
      <Text size="S" as="p">
        {project.owner?.name ?? "進行役"}さんから、進行役の引き継ぎを頼まれています。
        受けるとあなたが進行役になり、{project.owner?.name ?? "進行役"}さんは副進行役になります。
      </Text>
      <div className="mt-3 flex flex-wrap gap-2">
        <Button
          variant="primary"
          size="sm"
          busy={busy}
          onClick={() => run(() => acceptOwnerTransfer(project.id), "進行役を引き継ぎました。")}
        >
          引き継ぐ
        </Button>
        <Button
          variant="ghost"
          size="sm"
          disabled={busy}
          onClick={() => run(() => cancelOwnerTransfer(project.id), "引き継ぎを断りました。")}
        >
          断る
        </Button>
      </div>
    </Panel>
  );
}
