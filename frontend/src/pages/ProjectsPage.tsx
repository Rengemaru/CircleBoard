import { useEffect, useMemo, useState } from "react";
import { TagChip } from "../components/TagChip";
import { PostCardLink } from "../components/PostCardLink";
import { toPlainText } from "../lib/markdown";
import { Badge } from "../components/ui/Badge";
import { PROJECT_PHASE } from "../lib/projectPhase";
import { Link, useSearchParams } from "react-router-dom";
import { AnchorButton, Base, Cluster, Stack, Text } from "smarthr-ui";
import { LoginRequired } from "../components/LoginRequired";
import { SessionUnavailable } from "../components/SessionUnavailable";
import { MemberPage } from "../components/MemberPage";
import { PageHeading } from "../components/ui/PageHeading";
import { FilterButton, FilterRow } from "../components/ui/FilterRow";
import { TagFilter } from "../components/TagFilter";
import { TitleSearch } from "../components/TitleSearch";
import { Note } from "../components/ui/Note";
import { fetchProjects } from "../api/projects";
import { fetchTags } from "../api/tags";
import { useCurrentUser } from "../hooks/useCurrentUser";
import type { Tag } from "../types/event";
import type { ProjectPhase, ProjectSummary } from "../types/project";

// プロジェクト一覧(wireframes/wireframe-member.html ④)。要ログイン。
//
// 既定は募集〜実行（構想と完了は出ない。サーバー側で絞っている）。
// 並び順はフェーズの番号順。
//
// 絞り込みはフェーズを3つにまとめる。立ち上げと計画はどちらも
// 「メンバーが決まって準備している」状態で、見る人にとって分ける意味が薄い
// (サイネージの「準備中」と同じまとめ方。決定事項 §12.1)
type PhaseFilter = "all" | "recruiting" | "preparing" | "executing";

const PHASE_FILTER: Record<PhaseFilter, { label: string; phases: ProjectPhase[] }> = {
  all: { label: "すべて", phases: [] },
  recruiting: { label: "募集中", phases: ["recruiting"] },
  preparing: { label: "立ち上げ・計画", phases: ["kickoff", "planning"] },
  executing: { label: "実行中", phases: ["executing"] },
};

function parsePhaseFilter(value: string | null): PhaseFilter {
  return value === "recruiting" || value === "preparing" || value === "executing" ? value : "all";
}

export function ProjectsPage() {
  const session = useCurrentUser();
  const { user, loading, failed } = session;

  // 絞り込みは ?phase= と ?tag_ids= で行い、URLで共有できる状態にする
  // （画面④の注記）。画面の中に状態を持たず、URLを唯一の状態にしている。
  // ?phase= の値は絞り込みのボタンの名前で、サーバーに送るフェーズとは別
  const [searchParams, setSearchParams] = useSearchParams();
  const phaseFilter = parsePhaseFilter(searchParams.get("phase"));
  // useMemo で参照を安定させる。毎レンダリングで新しい配列を作ると、
  // useEffect の依存として使えない
  const selectedTagIds = useMemo(() => parseTagIds(searchParams.get("tag_ids")), [searchParams]);
  // 企画名の部分一致。絞り込むのはサーバー(?q=)で、ここは語を持つだけ
  const query = searchParams.get("q") ?? "";

  const [projects, setProjects] = useState<ProjectSummary[] | null>(null);
  const [tags, setTags] = useState<Tag[]>([]);
  const [tagsError, setTagsError] = useState(false);
  const [error, setError] = useState<string | null>(null);

  useEffect(() => {
    if (loading || user === null) return;

    // 失敗を空配列に倒すと、通信できなかったのかタグが0件なのかを
    // 見分けられない。再試行の手がかりも消える(Issue #52)
    fetchTags()
      .then(setTags)
      .catch(() => setTagsError(true));
  }, [loading, user]);

  useEffect(() => {
    if (loading || user === null) return;

    // 絞り込みを変えるたびに読み直す。前の結果を消してから読むのではなく、
    // 届いた結果で置き換える。切り替えのたびに一瞬空になるのを避ける
    let cancelled = false;

    fetchProjects({
      phase: PHASE_FILTER[phaseFilter].phases,
      tagIds: selectedTagIds,
      q: query,
    })
      .then((result) => {
        if (cancelled) return;
        setProjects(result);
        setError(null);
      })
      .catch((e: unknown) => {
        if (cancelled) return;
        setError(e instanceof Error ? e.message : "読み込みに失敗しました");
      });

    // 素早く切り替えたとき、古い応答が後から届いて上書きするのを防ぐ
    return () => {
      cancelled = true;
    };
  }, [loading, user, phaseFilter, selectedTagIds, query]);

  // 絞り込みは片方を変えても、もう片方を保つ
  function updateParams(
    next: { phase?: PhaseFilter; tagIds?: number[]; q?: string },
    replace = false,
  ) {
    const params = new URLSearchParams(searchParams);
    const nextPhase = next.phase ?? phaseFilter;
    const nextTagIds = next.tagIds ?? selectedTagIds;
    const nextQuery = next.q ?? query;

    if (nextPhase === "all") params.delete("phase");
    else params.set("phase", nextPhase);

    // 選択が0件のときは絞り込まない（＝全件）。URLからもキーごと消す
    if (nextTagIds.length === 0) params.delete("tag_ids");
    else params.set("tag_ids", nextTagIds.join(","));

    if (nextQuery.trim() === "") params.delete("q");
    else params.set("q", nextQuery);

    setSearchParams(params, { replace });
  }

  function setTagIds(next: number[]) {
    updateParams({ tagIds: next });
  }

  // 検索語だけは履歴を積まない。1語打つたびに戻る先が増えると、
  // 戻るボタンで一覧の前に戻れなくなる
  function setQuery(next: string) {
    updateParams({ q: next }, true);
  }

  if (loading) {
    return (
      <MemberPage session={session}>
        <p className="text-[13px] text-gray-500">読み込み中…</p>
      </MemberPage>
    );
  }

  // ログイン状態を確かめられなかったときは、未ログインの案内を出さない(Issue #72)
  if (failed) {
    return (
      <MemberPage session={session}>
        <PageHeading title="プロジェクト" />
        <SessionUnavailable />
      </MemberPage>
    );
  }

  // 未ログインは API 自体が 401 を返す。画面側でも案内を出す
  if (user === null) {
    return (
      <MemberPage session={session}>
        <PageHeading title="プロジェクト" />
        <LoginRequired>プロジェクトの閲覧にはログインが必要です。</LoginRequired>
      </MemberPage>
    );
  }

  return (
    <MemberPage session={session}>
      <Stack gap="M">
        <Cluster align="center" justify="space-between">
          <Stack gap="XXS">
            <PageHeading title="プロジェクト" />
            <Text size="S" color="TEXT_GREY" leading="TIGHT">
              継続的に成果物を作る企画です。メンバーを募集しているものに参加できます
            </Text>
          </Stack>
          <AnchorButton elementAs={Link} to="/create?kind=project" variant="primary">
            プロジェクトを作成
          </AnchorButton>
        </Cluster>

        {/* リスト操作エリア（作成）は Base の外、一時操作エリア（絞り込み）は
            Base の中の上部。「よくあるリスト」パターン(smarthr-list.mdx) */}
        <Base overflow="hidden">
          {/* 検索は状態やタグより先に置く。どちらも決められた語からしか
              選べないので、名前を覚えている企画を探す入口はこちらになる */}
          <FilterRow label="企画名">
            <TitleSearch value={query} onChange={setQuery} label="企画名で検索" />
          </FilterRow>

          <FilterRow label="状態">
            {(Object.keys(PHASE_FILTER) as PhaseFilter[]).map((key) => (
              <FilterButton
                key={key}
                active={phaseFilter === key}
                onClick={() => updateParams({ phase: key })}
              >
                {PHASE_FILTER[key].label}
              </FilterButton>
            ))}
          </FilterRow>

          {tagsError && (
            <div className="border-b border-gray-200 p-3">
              <Text size="S" color="TEXT_GREY">
                タグを読み込めませんでした。ページを再読み込みしてください。
              </Text>
            </div>
          )}

          {/* 候補が増えても破綻しないよう、並べずに検索させる。
              ここでは新しいタグを作らせない(docs/spec-tags.md §3.6) */}
          {tags.length > 0 && (
            <FilterRow label="タグ">
              <TagFilter candidates={tags} selectedIds={selectedTagIds} onChange={setTagIds} />
            </FilterRow>
          )}

          {error !== null ? (
            <div className="p-4">
              <Note tone="danger">{error}</Note>
            </div>
          ) : projects === null ? (
            <EmptyRow>読み込み中…</EmptyRow>
          ) : projects.length === 0 ? (
            <EmptyRow>
              {/* 一覧は募集中と進行中の両方を出す。「募集中はありません」だと、
                  進行中があるのに隠れていると誤読される(Issue #53) */}
              {phaseFilter === "all" && selectedTagIds.length === 0 && query === ""
                ? "参加できるプロジェクトはありません。"
                : "条件に合うプロジェクトはありません。条件を変えて試してください。"}
            </EmptyRow>
          ) : (
            <ul className="divide-y divide-gray-200">
              {projects.map((project) => (
                <ProjectRow key={project.id} project={project} />
              ))}
            </ul>
          )}
        </Base>
      </Stack>
    </MemberPage>
  );
}

// "1,3" を [1, 3] にする。数字でないものは捨てる。
// URLを手で書き換えられても壊れないようにする
function parseTagIds(raw: string | null): number[] {
  if (raw === null) return [];

  return raw
    .split(",")
    .map((s) => Number(s))
    .filter((n) => Number.isInteger(n) && n > 0);
}

function EmptyRow({ children }: { children: string }) {
  return (
    <div className="p-6">
      <Text size="S" color="TEXT_GREY">
        {children}
      </Text>
    </div>
  );
}

function ProjectRow({ project }: { project: ProjectSummary }) {
  return (
    <li>
      {/* カードの枠全体を詳細へのリンクにする(Issue #323)。当たり判定を
          タイトルの文字だけに絞ると押しにくいため、枠ごと1つの <a> にする */}
      <PostCardLink kind="project" id={project.id} className="p-4">
        <Stack gap="XXS">
          <Cluster align="center" gap="XS">
            {/* オブジェクトのライフサイクル上の状態は1つだけラベルにする */}
            <Badge tone={PROJECT_PHASE[project.phase].tone}>
              {PROJECT_PHASE[project.phase].label}
            </Badge>
            <Text size="S" color="TEXT_GREY" leading="TIGHT">
              {project.meeting_schedule ?? project.activity_schedule ?? "日程未定"} ・{" "}
              {formatMembers(project)}
            </Text>
          </Cluster>

          {/* 枠ごとリンクにしたので、タイトルはリンクを張らずただの見出しに戻す
              (Issue #186 でリンクと分かるようにしたが、枠が導線になったので不要) */}
          <Text size="M" weight="bold" leading="NORMAL">
            {project.title}
          </Text>

          {project.tags.length > 0 && (
            <ul className="flex flex-wrap gap-1">
              {project.tags.map((tag) => (
                <li key={tag.id}>
                  <TagChip name={tag.name} />
                </li>
              ))}
            </ul>
          )}

          {/* **記法を落として渡す。** Markdown のまま渡すと # や ** が見える。
              ブロック要素を入れると -webkit-line-clamp の「2行」の意味も変わる */}
          <Text size="S" color="TEXT_GREY" leading="TIGHT" maxLines={2}>
            {toPlainText(project.description)}
          </Text>
        </Stack>
      </PostCardLink>
    </li>
  );
}

function formatMembers(project: ProjectSummary): string {
  if (project.capacity === null) return `${project.participants_count}名`;
  return `${project.participants_count} / ${project.capacity}名`;
}
