import type { ProjectPhase } from "../types/project";

// プロジェクトのフェーズを、バッジの色と日本語名に直す
// (docs/features/spec-project-phases-Claude.md §1)。
//
// tone と label を1つの表にまとめているのは、片方だけ直して食い違うのを
// 防ぐため。一覧・詳細・マイページの3か所がここを読む。
//
// 色は「下書き(灰)→ 募集(青)→ 動いている(緑)→ 終わった(灰)」の4つに分ける。
// 立ち上げ・計画・実行を同じ緑にしているのは、どれも「メンバーが決まって動いている」
// 状態で、色を増やすと一覧が騒がしくなるため。名前で区別する。
//
// コンポーネントと同じファイルに置くと react-refresh の警告が出るので
// 別ファイルにしている（lib/grade.ts と同じ理由）。
export const PROJECT_PHASE: Record<
  ProjectPhase,
  { tone: "draft" | "recruiting" | "inprogress" | "completed"; label: string }
> = {
  concept: { tone: "draft", label: "構想" },
  recruiting: { tone: "recruiting", label: "募集中" },
  kickoff: { tone: "inprogress", label: "立ち上げ" },
  planning: { tone: "inprogress", label: "計画" },
  executing: { tone: "inprogress", label: "実行中" },
  done: { tone: "completed", label: "完了" },
};

// 次のフェーズへ進むボタンの文言。完了の先は無い
export const NEXT_PHASE_ACTION: Partial<Record<ProjectPhase, string>> = {
  concept: "募集に出す",
  recruiting: "立ち上げに進む",
  kickoff: "計画に進む",
  planning: "実行に進む",
  executing: "完了にする",
};

// 足りない項目(サーバーの missing)を、画面で読める名前にする。
// where は「どこで埋めるか」。フォームの列は編集画面、人と要件はこの画面で決める
export const MISSING_ITEM: Record<
  string,
  { label: string; where: "edit" | "members" | "requirements" }
> = {
  title: { label: "タイトル", where: "edit" },
  goal: { label: "何を作るか", where: "edit" },
  ends_on: { label: "終わる日", where: "edit" },
  weekly_hours: { label: "週に使う時間の目安", where: "edit" },
  contact_method: { label: "連絡手段", where: "edit" },
  participants: { label: "進行役のほかに参加者が1人以上", where: "members" },
  sub_leader: { label: "副進行役", where: "members" },
  core_members: { label: "コアメンバー（自分を含めて2人以上）", where: "members" },
  task_location: { label: "タスクの置き場所", where: "edit" },
  requirements: { label: "要件（1つ以上）", where: "requirements" },
  retrospective: { label: "振り返り", where: "edit" },
};
