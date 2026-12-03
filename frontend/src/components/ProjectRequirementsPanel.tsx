import { useState } from "react";
import { FormControl, Input, Select, Text } from "smarthr-ui";
import { Button } from "./ui/Button";
import { Note } from "./ui/Note";
import { Panel } from "./ui/Panel";
import { addRequirement, updateRequirement } from "../api/projects";
import type { ProjectRequirement, ProjectSummary, RequirementPriority } from "../types/project";

// 要件(「〜できる」の1行。docs/features/spec-project-phases-Claude.md §4)。
//
// 段階1は1行のリストと優先度だけ。画面ごと・コアループから書き出す案内は段階3で足す。
// 足すのは参加中のメンバーなら誰でも、直す・見送り・戻すのは運営する人だけ
// (spec-v2.2.md §4.1)。見送りは消さずに下にまとめ、戻せるようにする
type Props = {
  project: ProjectSummary;
  canManage: boolean;
  canAdd: boolean;
  onChanged: (project: ProjectSummary, message: string) => void;
  // 足したときは要件1件しか返らないので、詳細を読み直してもらう
  onAdded: (message: string) => void;
};

const PRIORITY_LABEL: Record<RequirementPriority, string> = {
  must: "必須",
  nice_to_have: "できれば",
  not_this_time: "今回はやらない",
};

const PRIORITY_OPTIONS = (Object.keys(PRIORITY_LABEL) as RequirementPriority[]).map((value) => ({
  label: PRIORITY_LABEL[value],
  value,
}));

// サーバー側の検証と同じ値(backend の ProjectRequirement::MAX_BODY_LENGTH)
const BODY_MAX = 80;

export function ProjectRequirementsPanel({
  project,
  canManage,
  canAdd,
  onChanged,
  onAdded,
}: Props) {
  const [body, setBody] = useState("");
  const [priority, setPriority] = useState<RequirementPriority>("must");
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState<string | null>(null);

  const kept = project.requirements.filter((r) => !r.shelved);
  const shelved = project.requirements.filter((r) => r.shelved);

  async function run(action: () => Promise<void>) {
    setBusy(true);
    setError(null);
    try {
      await action();
    } catch (e: unknown) {
      setError(e instanceof Error ? e.message : "操作に失敗しました");
    } finally {
      setBusy(false);
    }
  }

  function update(
    requirement: ProjectRequirement,
    input: Parameters<typeof updateRequirement>[2],
    message: string,
  ) {
    return run(async () =>
      onChanged(await updateRequirement(project.id, requirement.id, input), message),
    );
  }

  function add(event: React.FormEvent) {
    event.preventDefault();
    return run(async () => {
      await addRequirement(project.id, { body, priority });
      setBody("");
      onAdded("要件を足しました。");
    });
  }

  // 構想ではまだ決めない。立ち上げで書き始める(決定事項 §4.1)
  if (project.phase === "concept") return null;

  return (
    <Panel title={`要件 ${kept.length}件`}>
      {error !== null && <Note tone="danger">{error}</Note>}

      {kept.length === 0 ? (
        <Text size="S" color="TEXT_GREY" as="p">
          まだ要件がありません。立ち上げを終えるには、要件が1つ以上要ります。
        </Text>
      ) : (
        <ul className="divide-y divide-gray-200">
          {kept.map((requirement) => (
            <li key={requirement.id} className="flex flex-wrap items-center gap-3 py-2">
              <span className="grow text-[14px]">{requirement.body}</span>
              {canManage ? (
                <>
                  <Select
                    aria-label={`「${requirement.body}」の優先度`}
                    value={requirement.priority}
                    options={PRIORITY_OPTIONS}
                    disabled={busy}
                    onChangeValue={(value) =>
                      update(
                        requirement,
                        { priority: value },
                        `優先度を「${PRIORITY_LABEL[value]}」にしました。`,
                      )
                    }
                  />
                  <Button
                    variant="ghost"
                    size="sm"
                    disabled={busy}
                    onClick={() =>
                      update(requirement, { shelved: true }, "要件を見送りにしました。")
                    }
                  >
                    見送る
                  </Button>
                </>
              ) : (
                <Text size="S" color="TEXT_GREY">
                  {PRIORITY_LABEL[requirement.priority]}
                </Text>
              )}
            </li>
          ))}
        </ul>
      )}

      {canAdd && (
        <form onSubmit={add} className="mt-4 flex flex-wrap items-end gap-2">
          <div className="min-w-[16rem] grow">
            <FormControl
              label="要件を足す"
              helpMessage="「〜できる」の1行で。「と」が入っていたら2つに分けます。最初は3〜10個が目安です"
              exampleMessage="部員が部室の空きを見られる"
            >
              <Input
                value={body}
                onChange={(e) => setBody(e.target.value)}
                maxLength={BODY_MAX}
                required
                width="100%"
              />
            </FormControl>
          </div>
          <Select
            aria-label="足す要件の優先度"
            value={priority}
            options={PRIORITY_OPTIONS}
            onChangeValue={(value) => setPriority(value)}
          />
          <Button type="submit" variant="default" size="sm" busy={busy}>
            足す
          </Button>
        </form>
      )}

      {shelved.length > 0 && (
        <details className="mt-4 text-[13px]">
          <summary className="cursor-pointer text-gray-600">
            見送った要件 {shelved.length}件
          </summary>
          <ul className="mt-2 divide-y divide-gray-200">
            {shelved.map((requirement) => (
              <li
                key={requirement.id}
                className="flex flex-wrap items-center gap-3 py-2 text-gray-500"
              >
                <span className="grow line-through">{requirement.body}</span>
                {canManage && (
                  <Button
                    variant="ghost"
                    size="sm"
                    disabled={busy}
                    onClick={() => update(requirement, { shelved: false }, "要件を戻しました。")}
                  >
                    戻す
                  </Button>
                )}
              </li>
            ))}
          </ul>
        </details>
      )}
    </Panel>
  );
}
