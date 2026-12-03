import type { ProjectFormInput } from "../api/projects";
import type { ProjectSummary } from "../types/project";

// プロジェクトの作成・編集のフォームの値(components/ProjectFormFields.tsx が出す欄)。
//
// 画面では文字列で持ち、送るときに型を直す。数値の欄を number で持つと、
// 空欄(=未入力)と 0 の区別がつかなくなるため。
// コンポーネントと同じファイルに置くと react-refresh の警告が出るので分けている
export type ProjectFormState = {
  goal: string;
  endsOn: string;
  weeklyHours: string;
  contactMethod: string;
  meetingSchedule: string;
  recruitingRoles: string;
  capacity: string;
  taskLocation: "" | "circleboard";
  retrospective: string;
  deliverableUrl: string;
};

export const EMPTY_PROJECT_FORM: ProjectFormState = {
  goal: "",
  endsOn: "",
  weeklyHours: "",
  contactMethod: "",
  meetingSchedule: "",
  recruitingRoles: "",
  capacity: "",
  taskLocation: "",
  retrospective: "",
  deliverableUrl: "",
};

export function projectFormFrom(project: ProjectSummary): ProjectFormState {
  return {
    goal: project.goal ?? "",
    endsOn: project.ends_on ?? "",
    weeklyHours: project.weekly_hours === null ? "" : String(project.weekly_hours),
    contactMethod: project.contact_method ?? "",
    meetingSchedule: project.meeting_schedule ?? "",
    recruitingRoles: project.recruiting_roles ?? "",
    capacity: project.capacity === null ? "" : String(project.capacity),
    taskLocation: project.task_location === "circleboard" ? "circleboard" : "",
    retrospective: project.retrospective ?? "",
    deliverableUrl: project.deliverable_url ?? "",
  };
}

// 空欄は null で送る。空文字を送ると「空文字の値」が保存され、
// サーバーの「埋まっているか」の判定(blank?)とも食い違う
const textOrNull = (value: string) => (value.trim() === "" ? null : value);
const numberOrNull = (value: string) => (value === "" ? null : Number(value));

export function projectFormPayload(form: ProjectFormState): ProjectFormInput {
  return {
    goal: textOrNull(form.goal),
    ends_on: textOrNull(form.endsOn),
    weekly_hours: numberOrNull(form.weeklyHours),
    contact_method: textOrNull(form.contactMethod),
    meeting_schedule: textOrNull(form.meetingSchedule),
    recruiting_roles: textOrNull(form.recruitingRoles),
    capacity: numberOrNull(form.capacity),
    task_location: form.taskLocation === "" ? null : form.taskLocation,
    retrospective: textOrNull(form.retrospective),
    deliverable_url: textOrNull(form.deliverableUrl),
  };
}
