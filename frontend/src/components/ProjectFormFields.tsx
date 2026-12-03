import type { ReactNode } from "react";
import { FormControl, Input, Select, Stack, StatusLabel, Textarea } from "smarthr-ui";
import { Panel } from "./ui/Panel";
import { PROJECT_PHASES, type ProjectPhase } from "../types/project";
import type { ProjectFormState } from "../lib/projectForm";

// プロジェクトの作成・編集の欄を、フェーズごとの節に分けて出す
// (docs/features/spec-project-phases-Claude.md §1)。
//
// 決めることがフェーズの順に並ぶので、初めて進行役をする人も上から埋めていけばよい。
// 作成(構想)では構想の節だけを出す。募集から先は、構想を育ててから決めればよい。
//
// 「必須」はサーバーが「そのフェーズを出る(入る)とき」に見る。保存のたびには求めないので、
// required は付けず、いつ要るかをラベルで示す
type Props = {
  // タイトルと説明の欄はイベントと共通なので、作成画面から受け取って構想の節に置く
  title: ReactNode;
  description: ReactNode;
  value: ProjectFormState;
  onChange: (patch: Partial<ProjectFormState>) => void;
  // 作成のときは null(構想で作る)
  phase: ProjectPhase | null;
};

// サーバー側の検証と同じ値(backend の Project::MAX_* )
const GOAL_MAX = 1000;
const SHORT_TEXT_MAX = 100;
const RETROSPECTIVE_MAX = 300;
const URL_MAX = 2000;
const WEEKLY_HOURS_MAX = 168;
const CAPACITY_MAX = 1000;

const OPTIONAL = <StatusLabel type="grey">任意</StatusLabel>;
const label = (text: string) => <StatusLabel type="blue">{text}</StatusLabel>;

export function ProjectFormFields({ title, description, value, onChange, phase }: Props) {
  const creating = phase === null;
  const reached = (target: ProjectPhase) =>
    phase !== null && PROJECT_PHASES.indexOf(phase) >= PROJECT_PHASES.indexOf(target);

  return (
    <>
      <Panel title="構想で決めること">
        <Stack gap={1.25}>
          {title}
          <FormControl
            label="何を作るか"
            statusLabels={label("募集に出すときに必須")}
            helpMessage="一言で。詳しいことは下の「説明」に書けます"
            exampleMessage="部室の予約を Web で取れるアプリ"
          >
            <Textarea
              value={value.goal}
              onChange={(e) => onChange({ goal: e.target.value })}
              rows={2}
              maxLetters={GOAL_MAX}
              width="100%"
            />
          </FormControl>
          <FormControl label="終わる日" statusLabels={label("募集に出すときに必須")}>
            <Input
              type="date"
              value={value.endsOn}
              onChange={(e) => onChange({ endsOn: e.target.value })}
              width="100%"
            />
          </FormControl>
          {description}
        </Stack>
      </Panel>

      {!creating && (
        <Panel title="募集で決めること">
          <Stack gap={1.25}>
            <FormControl
              label="週に使う時間の目安（時間）"
              statusLabels={label("募集に出すときに必須")}
            >
              <Input
                type="number"
                value={value.weeklyHours}
                onChange={(e) => onChange({ weeklyHours: e.target.value })}
                min={1}
                max={WEEKLY_HOURS_MAX}
                width="100%"
              />
            </FormControl>
            <FormControl
              label="連絡手段"
              statusLabels={label("募集に出すときに必須")}
              exampleMessage="Discord の #webapp チャンネル"
            >
              <Input
                value={value.contactMethod}
                onChange={(e) => onChange({ contactMethod: e.target.value })}
                maxLength={SHORT_TEXT_MAX}
                width="100%"
              />
            </FormControl>
            <FormControl
              label="定例"
              statusLabels={OPTIONAL}
              helpMessage="するなら日時と場所。しないなら空欄で構いません"
              exampleMessage="毎週水曜 19:00〜 部室"
            >
              <Input
                value={value.meetingSchedule}
                onChange={(e) => onChange({ meetingSchedule: e.target.value })}
                maxLength={SHORT_TEXT_MAX}
                width="100%"
              />
            </FormControl>
            <FormControl
              label="探している人"
              statusLabels={OPTIONAL}
              exampleMessage="フロントエンド・未経験OK"
            >
              <Input
                value={value.recruitingRoles}
                onChange={(e) => onChange({ recruitingRoles: e.target.value })}
                maxLength={SHORT_TEXT_MAX}
                width="100%"
              />
            </FormControl>
            <FormControl
              label="定員"
              statusLabels={OPTIONAL}
              helpMessage="空欄にすると無制限になります"
            >
              <Input
                type="number"
                value={value.capacity}
                onChange={(e) => onChange({ capacity: e.target.value })}
                min={1}
                max={CAPACITY_MAX}
                width="100%"
              />
            </FormControl>
          </Stack>
        </Panel>
      )}

      {reached("kickoff") && (
        <Panel title="立ち上げで決めること">
          {/* 副進行役・コアメンバー・要件は、参加者を選ぶのでプロジェクトの画面で決める */}
          <FormControl
            label="タスクの置き場所"
            statusLabels={label("立ち上げを終えるときに必須")}
            helpMessage="GitHub との連携は準備中です"
          >
            <Select
              value={value.taskLocation}
              options={[
                { label: "選んでください", value: "" },
                { label: "CircleBoard", value: "circleboard" },
              ]}
              onChangeValue={(next) =>
                onChange({ taskLocation: next === "circleboard" ? next : "" })
              }
              width="100%"
            />
          </FormControl>
        </Panel>
      )}

      {reached("executing") && (
        <Panel title="完了で書くこと">
          <Stack gap={1.25}>
            <FormControl
              label="振り返り（3行）"
              statusLabels={label("完了にするときに必須")}
              helpMessage="うまくいったこと・困ったこと・次にやるなら、を1行ずつ"
            >
              <Textarea
                value={value.retrospective}
                onChange={(e) => onChange({ retrospective: e.target.value })}
                rows={3}
                maxLetters={RETROSPECTIVE_MAX}
                width="100%"
              />
            </FormControl>
            <FormControl
              label="成果物の URL"
              statusLabels={OPTIONAL}
              helpMessage="ゲームや、公開していないものは空欄で構いません"
            >
              <Input
                type="url"
                value={value.deliverableUrl}
                onChange={(e) => onChange({ deliverableUrl: e.target.value })}
                maxLength={URL_MAX}
                width="100%"
              />
            </FormControl>
          </Stack>
        </Panel>
      )}
    </>
  );
}
