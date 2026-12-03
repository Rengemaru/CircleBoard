import { useState } from "react";
import { Link } from "react-router-dom";
import { Text, TextLink } from "smarthr-ui";
import { Button } from "./ui/Button";
import { Modal } from "./ui/Modal";
import { Note } from "./ui/Note";
import { Panel } from "./ui/Panel";
import { ApiError } from "../api/client";
import { changePhase, closeRecruitment, openRecruitment } from "../api/projects";
import { MISSING_ITEM, NEXT_PHASE_ACTION, PROJECT_PHASE } from "../lib/projectPhase";
import { PROJECT_PHASES, type ProjectSummary } from "../types/project";

// プロジェクトのフェーズを見せ、進行役・副進行役・管理者には動かす操作を出す
// (docs/features/spec-project-phases-Claude.md §1・§2)。
//
// 修理受付の「いまどの段階で、次に何を決めればよいか」の型(決定事項 §2.3)。
// 段の並びはメンバー全員に見せる。操作のボタンは運営する人にだけ出すが、
// 権限はサーバーが見る(画面で隠すのは表示の話。AGENTS.md §3-2)
type Props = {
  project: ProjectSummary;
  canManage: boolean;
  // 操作が成功したら、サーバーが返した更新後の詳細を渡す
  onChanged: (project: ProjectSummary, message: string) => void;
};

const CLOSE_REASON: Record<string, string> = {
  capacity: "定員に達したので募集を閉じました。",
  manual: "募集を閉じています。",
  kickoff: "立ち上げに進んだので募集を閉じました。",
};

export function ProjectPhasePanel({ project, canManage, onChanged }: Props) {
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState<string | null>(null);
  const [goingBack, setGoingBack] = useState(false);

  const index = PROJECT_PHASES.indexOf(project.phase);
  const next = PROJECT_PHASES[index + 1];
  const previous = index > 0 ? PROJECT_PHASES[index - 1] : undefined;
  const nextAction = NEXT_PHASE_ACTION[project.phase];

  async function run(action: () => Promise<ProjectSummary>, message: string) {
    setBusy(true);
    setError(null);
    try {
      onChanged(await action(), message);
      setGoingBack(false);
    } catch (e: unknown) {
      // 足りない項目は下の「次にやること」に出ているので、ここは一文だけでよい
      setError(e instanceof ApiError || e instanceof Error ? e.message : "操作に失敗しました");
    } finally {
      setBusy(false);
    }
  }

  return (
    <Panel title="いまの段階">
      {/* 段の並び。今の段だけを強く、通ってきた段は薄い色で見せる */}
      <ol className="flex flex-wrap gap-x-1 gap-y-2 text-[13px]" aria-label="フェーズ">
        {PROJECT_PHASES.map((phase, i) => (
          <li
            key={phase}
            aria-current={phase === project.phase ? "step" : undefined}
            className={
              phase === project.phase
                ? "rounded bg-blue-700 px-2.5 py-1 font-bold text-white"
                : i < index
                  ? "rounded bg-gray-100 px-2.5 py-1 text-gray-600"
                  : "rounded border border-gray-200 px-2.5 py-1 text-gray-500"
            }
          >
            {PROJECT_PHASE[phase].label}
          </li>
        ))}
      </ol>

      <RecruitmentState project={project} />

      {project.missing.length > 0 && next !== undefined && (
        <div className="mt-4">
          <Text as="p" weight="bold" size="S">
            次に進むには、これを決めてください
          </Text>
          <ul className="mt-1.5 list-disc pl-5 text-[13px]">
            {project.missing.map((name) => (
              <li key={name}>
                {MISSING_ITEM[name]?.label ?? name}
                {MISSING_ITEM[name]?.where === "edit" && canManage && (
                  <>
                    {"（"}
                    <TextLink elementAs={Link} to={`/projects/${project.id}/edit`} size="S">
                      編集画面で入力
                    </TextLink>
                    {"）"}
                  </>
                )}
              </li>
            ))}
          </ul>
        </div>
      )}

      {error !== null && (
        <div className="mt-3">
          <Note tone="danger">{error}</Note>
        </div>
      )}

      {canManage && (
        <div className="mt-4 flex flex-wrap gap-2">
          {next !== undefined && nextAction !== undefined && (
            <Button
              variant="primary"
              size="sm"
              busy={busy}
              disabled={project.missing.length > 0}
              onClick={() =>
                run(
                  () => changePhase(project.id, next),
                  `「${PROJECT_PHASE[next].label}」に進みました。`,
                )
              }
            >
              {nextAction}
            </Button>
          )}
          <RecruitmentButtons project={project} busy={busy} run={run} />
          {previous !== undefined && (
            <Button variant="ghost" size="sm" disabled={busy} onClick={() => setGoingBack(true)}>
              1つ前に戻す
            </Button>
          )}
        </div>
      )}

      {goingBack && previous !== undefined && (
        <Modal
          title={`「${PROJECT_PHASE[previous].label}」に戻しますか？`}
          confirmLabel="戻す"
          busy={busy}
          onCancel={() => setGoingBack(false)}
          onConfirm={() =>
            run(
              () => changePhase(project.id, previous),
              `「${PROJECT_PHASE[previous].label}」に戻しました。`,
            )
          }
        >
          <p>
            入力した内容はそのまま残ります。
            {previous === "concept" && (
              <>
                <br />
                <strong>構想に戻すと募集を閉じ、参加者からも見えなくなります。</strong>
              </>
            )}
          </p>
        </Modal>
      )}
    </Panel>
  );
}

// 募集の状態。フェーズ1では「募集中」、立ち上げ以降では「メンバー募集（追加募集）」
function RecruitmentState({ project }: { project: ProjectSummary }) {
  if (project.phase === "concept" || project.phase === "done") return null;

  if (project.recruiting) {
    return (
      <Text as="p" size="S" className="mt-3">
        {project.phase === "recruiting"
          ? "メンバーを募集しています。"
          : "メンバーを追加で募集しています。"}
      </Text>
    );
  }

  const closed = project.recruitment_closed;
  return (
    <Text as="p" size="S" color="TEXT_GREY" className="mt-3">
      {closed === null
        ? "募集はしていません。"
        : (CLOSE_REASON[closed.reason] ?? "募集を閉じています。")}
    </Text>
  );
}

// 募集を閉じる・追加募集を始める。構想と完了では募集できない
function RecruitmentButtons({
  project,
  busy,
  run,
}: {
  project: ProjectSummary;
  busy: boolean;
  run: (action: () => Promise<ProjectSummary>, message: string) => void;
}) {
  if (project.phase === "concept" || project.phase === "done") return null;

  return project.recruiting ? (
    <Button
      variant="default"
      size="sm"
      disabled={busy}
      onClick={() => run(() => closeRecruitment(project.id), "募集を閉じました。")}
    >
      募集を閉じる
    </Button>
  ) : (
    <Button
      variant="default"
      size="sm"
      disabled={busy}
      onClick={() => run(() => openRecruitment(project.id), "メンバーの募集を始めました。")}
    >
      {project.phase === "recruiting" ? "募集を再開する" : "追加で募集する"}
    </Button>
  );
}
