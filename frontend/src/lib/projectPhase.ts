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
