import { Link } from "react-router-dom";
import { Base, Section, Stack, Text } from "smarthr-ui";
import { SectionHeading } from "./ui/SectionHeading";
import { MISSING_ITEM, PROJECT_PHASE } from "../lib/projectPhase";
import type { NotificationItem } from "../api/notifications";

// アプリ内通知(Issue #292)。**あるときだけ出す。**
//
// 脱退申請は、オーナーが自分でプロジェクトの詳細を開かない限り気づけない。
// 申請した側は待っているのに、された側は来ていることを知らない状態になる。
// 段階1で、プロジェクトの運営で対応すべきこと(次にやること・まだ募集しますか・
// 終わる日を過ぎた・引き継ぎ)も並ぶようになった(spec-project-phases-Claude.md §6)。
//
// **操作のボタンはここに置かない。** 同じ操作UIが2箇所に増えると、
// 片方だけ直して食い違う。気づく所と操作する所を分け、ここからは
// プロジェクトの詳細へ送るだけにする。
//
// 取得に失敗しても何も出さない。「通知が取れませんでした」は、
// 用が無い人には意味が無く、ホームを開くたびに出ると邪魔になる
export function NotificationSection({ items }: { items: NotificationItem[] }) {
  if (items.length === 0) return null;

  return (
    <Section>
      <SectionHeading>お知らせ（{items.length}件）</SectionHeading>
      <Stack gap={0.5}>
        {items.map((item, index) => (
          <Base key={`${item.type}-${item.project.id}-${index}`} padding={1} overflow="auto">
            <NotificationBody item={item} />
          </Base>
        ))}
      </Stack>
    </Section>
  );
}

function ProjectLink({ project }: { project: { id: number; title: string } }) {
  return (
    <Link to={`/projects/${project.id}`} className="mx-1 underline">
      {project.title}
    </Link>
  );
}

function NotificationBody({ item }: { item: NotificationItem }) {
  switch (item.type) {
    case "project_withdrawal":
      return (
        <>
          <Text size="S" as="p">
            {/* user は退会で null になりうる。「誰か」が抜けたい事実は残る */}
            <strong>{item.user?.name ?? "退会したメンバー"}</strong>
            さんが
            <ProjectLink project={item.project} />
            からの脱退を申請しています。
          </Text>
          <Text size="S" color="TEXT_GREY" as="p">
            {formatDate(item.requested_at)}に申請されました。承認か却下をしてください
          </Text>
        </>
      );
    case "project_owner_transfer":
      return (
        <Text size="S" as="p">
          <strong>{item.owner?.name ?? "進行役"}</strong>さんから
          <ProjectLink project={item.project} />
          の進行役の引き継ぎを頼まれています。
        </Text>
      );
    case "project_recruitment_check":
      return (
        <>
          <Text size="S" as="p">
            <ProjectLink project={item.project} />
            の募集を始めて30日たちました。まだ募集しますか？
          </Text>
          <Text size="S" color="TEXT_GREY" as="p">
            答えないと、7日後に募集を閉じたことになります
          </Text>
        </>
      );
    case "project_end_date_passed":
      return (
        <>
          <Text size="S" as="p">
            <ProjectLink project={item.project} />
            の終わる日（{formatDate(item.ends_on)}）を過ぎました。
          </Text>
          <Text size="S" color="TEXT_GREY" as="p">
            完了にする・終わる日を延ばす・次のシーズンを立てる、のどれかを選んでください
          </Text>
        </>
      );
    case "project_next_step":
      return (
        <>
          <Text size="S" as="p">
            <ProjectLink project={item.project} />（{PROJECT_PHASE[item.phase].label}
            ）で次に決めること
          </Text>
          <Text size="S" color="TEXT_GREY" as="p">
            {item.missing.map((name) => MISSING_ITEM[name]?.label ?? name).join("・")}
          </Text>
        </>
      );
  }
}

// 「いつか」が分かれば十分なので日付だけ。放置の長さが読める
function formatDate(iso: string): string {
  const at = new Date(iso);
  return `${at.getMonth() + 1}/${at.getDate()}`;
}
