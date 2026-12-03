import { useCallback, useEffect, useState } from "react";
import { TagChip } from "../components/TagChip";
import { Link, useParams } from "react-router-dom";
import { DefinitionList, DefinitionListItem, Text, TextLink } from "smarthr-ui";
import { LoginRequired } from "../components/LoginRequired";
import { SessionUnavailable } from "../components/SessionUnavailable";
import { MemberPage } from "../components/MemberPage";
import { UserCard } from "../components/UserCard";
import { Badge } from "../components/ui/Badge";
import { PROJECT_PHASE } from "../lib/projectPhase";
import { Button } from "../components/ui/Button";
import { Modal } from "../components/ui/Modal";
import { Note } from "../components/ui/Note";
import { PageHeading } from "../components/ui/PageHeading";
import { Panel } from "../components/ui/Panel";
import { PostDescription } from "../components/PostDescription";
import { ProjectPhasePanel } from "../components/ProjectPhasePanel";
import { ProjectMembersPanel } from "../components/ProjectMembersPanel";
import { OwnerTransferPanel } from "../components/OwnerTransferPanel";
import { ProjectRequirementsPanel } from "../components/ProjectRequirementsPanel";
import { DetailActionBar } from "../components/DetailActionBar";
import { ACTION_BAR_BUTTON, ACTION_BAR_CTA } from "../components/actionBarButton";
import { apiFetch } from "../api/client";
import { LinkButton } from "../components/ui/LinkButton";
import { useCurrentUser } from "../hooks/useCurrentUser";
import { useFlash } from "../lib/flash";
import {
  approveWithdrawal,
  cancelWithdrawalRequest,
  rejectWithdrawal,
  requestWithdrawal,
} from "../api/projects";
import type { ProjectSummary } from "../types/project";

// プロジェクト詳細(wireframes/wireframe-member.html ⑤)。要ログイン。
//
// 脱退は申請制(docs/api-spec.md「プロジェクトの脱退」)。押した時点では抜けず、
// owner が承認して初めて抜ける。プロジェクトは継続的に成果物を作る活動で、
// 黙って抜けられると owner が引き継ぎを考えられないため。
// プロジェクト名が分かるまでの画面名。どの分岐でも PageHeading を通さないと
// document.title が書き換わらず、SPA では前の画面のタブ名が残る
// (PR #135、Issue #185)
const FALLBACK_TITLE = "プロジェクト";

export function ProjectDetailPage() {
  const { id } = useParams();
  const session = useCurrentUser();
  const { user, loading, failed } = session;
  const flash = useFlash();
  const [project, setProject] = useState<ProjectSummary | null>(null);
  const [error, setError] = useState<string | null>(null);
  const [notice, setNotice] = useState<string | null>(null);
  const [busy, setBusy] = useState(false);
  // 参加は自分では取り消せないので、押す前に確認する(Issue #42)
  const [confirming, setConfirming] = useState(false);
  // 脱退も押した時点では戻せないので、同じく確認を挟む
  const [withdrawing, setWithdrawing] = useState(false);

  // 再読み込みに成功したらエラーを消す。消さないと、通信が直ったあとも
  // 赤い帯が残り続け、失敗したのか成功したのかが判別できない(Issue #44)
  const load = useCallback(() => {
    apiFetch<ProjectSummary>(`/api/projects/${id}`)
      .then((result) => {
        setProject(result);
        setError(null);
      })
      .catch((e: unknown) => setError(toMessage(e)));
  }, [id]);

  useEffect(() => {
    if (loading || user === null) return;
    load();
  }, [loading, user, load]);

  // 成功しても load() するだけだと、押せたのか無視されたのかが分からない。
  // 何が起きたかを message で受け取って出す(AdminUsersPage と同じ)
  async function run(action: () => Promise<void>, message: string) {
    setBusy(true);
    setError(null);
    setNotice(null);
    try {
      await action();
      setWithdrawing(false);
      setNotice(message);
      load();
    } catch (e: unknown) {
      setError(toMessage(e));
    } finally {
      setBusy(false);
    }
  }

  async function join() {
    setBusy(true);
    setError(null);
    try {
      await apiFetch<unknown>(`/api/projects/${id}/participation`, { method: "POST" });
      setConfirming(false);
      load();
    } catch (e: unknown) {
      setError(toMessage(e));
    } finally {
      setBusy(false);
    }
  }

  if (loading) {
    return (
      <MemberPage session={session}>
        <PageHeading title={FALLBACK_TITLE} />
        <Text size="S" color="TEXT_GREY">
          読み込み中…
        </Text>
      </MemberPage>
    );
  }

  // ログイン状態を確かめられなかったときは、未ログインの案内を出さない(Issue #72)
  if (failed) {
    return (
      <MemberPage session={session}>
        <PageHeading title={FALLBACK_TITLE} />
        <SessionUnavailable />
      </MemberPage>
    );
  }

  if (user === null) {
    return (
      <MemberPage session={session}>
        <PageHeading title={FALLBACK_TITLE} />
        <LoginRequired>プロジェクトの閲覧にはログインが必要です。</LoginRequired>
      </MemberPage>
    );
  }

  if (error !== null && project === null) {
    return (
      <MemberPage session={session}>
        <PageHeading title={FALLBACK_TITLE} />
        <Note tone="danger">{error}</Note>
      </MemberPage>
    );
  }
  if (project === null) {
    return (
      <MemberPage session={session}>
        <PageHeading title={FALLBACK_TITLE} />
        <Text size="S" color="TEXT_GREY">
          読み込み中…
        </Text>
      </MemberPage>
    );
  }

  const full = project.capacity !== null && project.participants_count >= project.capacity;
  // 進行役・副進行役・管理者が運営できる(spec-v2.2.md §4.1)。
  // ボタンを出すかどうかの表示の話で、権限はサーバーが見る
  const canManage =
    user.role === "admin" ||
    project.current_user_role === "owner" ||
    project.current_user_role === "sub_leader";

  // 主催者は参加表明できない(Issue #307)。サーバーが422で弾く
  const isOwner = project.owner?.id === user.id;
  // **主操作が無いときは編集を primary に昇格させる。** 主催者にとっては
  // 編集がこの画面の主操作で、参加や脱退の導線は出さない
  const action = participationAction({
    project,
    isOwner,
    full,
    busy,
    onJoin: () => setConfirming(true),
    onRequestWithdrawal: () => setWithdrawing(true),
    onCancelRequest: () =>
      run(() => cancelWithdrawalRequest(Number(id)), "脱退の申請を取り下げました。"),
  });
  // 運営の操作はどれも更新後の詳細を返すので、それで描き直して何をしたかを伝える
  function onChanged(updated: ProjectSummary, message: string) {
    setProject(updated);
    setError(null);
    setNotice(message);
  }

  const edit = canManage ? (
    <LinkButton to={`/projects/${project.id}/edit`} variant="default" className={ACTION_BAR_BUTTON}>
      編集
    </LinkButton>
  ) : null;

  return (
    <MemberPage session={session}>
      <div className="mb-3">
        <TextLink elementAs={Link} to="/projects" size="XS">
          ← プロジェクト一覧
        </TextLink>
      </div>

      {/* 作成直後だけ出す。画面が変わるだけでは「作られた」と言い切れない */}
      {flash !== null && <Note tone="success">{flash}</Note>}

      <Panel>
        <div className="flex flex-wrap items-center gap-2">
          <Badge tone={PROJECT_PHASE[project.phase].tone}>
            {PROJECT_PHASE[project.phase].label}
          </Badge>
          {project.tags.map((tag) => (
            <TagChip key={tag.id} name={tag.name} />
          ))}
        </div>

        {/* PageHeading を通すとタブにも企画名が出る。
            size は XL。smarthr-ui は太さではなく大きさで階層を作るので、
            既定の L だとパネル内の他の情報に埋もれる(PR #134 と同じ) */}
        <PageHeading title={project.title} className="mt-2.5" size="XL" />

        {/* 「いつ活動して・いつ集まって・あと何枠か」は参加を決めるのに
            一緒に見る情報なので横に並べる
            (SmartHR「関連性のある項目は横に並べて関連性を伝える」) */}
        <DefinitionList className="mt-4 border-t border-gray-200 pt-4">
          {project.activity_schedule !== null && (
            <DefinitionListItem term="活動日" maxColumns={3}>
              {project.activity_schedule}
            </DefinitionListItem>
          )}
          {project.meeting_schedule !== null && (
            <DefinitionListItem term="MTG" maxColumns={3}>
              {project.meeting_schedule}
            </DefinitionListItem>
          )}
          {/* 定員なしのときに「残り null枠」と出さない */}
          <DefinitionListItem term="残り枠" maxColumns={3}>
            {formatRemaining(project)}
          </DefinitionListItem>
        </DefinitionList>
      </Panel>

      <ProjectPhasePanel project={project} canManage={canManage} onChanged={onChanged} />

      <PostDescription source={project.description} />

      <ProjectMembersPanel
        project={project}
        canManage={canManage}
        canAppointSubLeader={user.role === "admin" || project.current_user_role === "owner"}
        onChanged={onChanged}
      />

      <OwnerTransferPanel project={project} onChanged={onChanged} />

      <ProjectRequirementsPanel
        project={project}
        canManage={canManage}
        canAdd={canManage || project.current_user_joined === true}
        onChanged={onChanged}
        onAdded={(message) => {
          setNotice(message);
          load();
        }}
      />

      {project.owner !== undefined && project.owner !== null && (
        <Panel title="進行役">
          <UserCard user={project.owner} />
        </Panel>
      )}

      {error !== null && <Note tone="danger">{error}</Note>}

      {notice !== null && <Note tone="success">{notice}</Note>}

      {/* **説明は本文に残し、操作はバーへ移した**(Issue #302)。
          「なぜ押せないのか」「いま申請中である」は読む情報で、
          ボタンの横に置くものではない */}
      <ParticipationNote project={project} isOwner={isOwner} full={full} />

      {/* owner と管理者にだけ返る。キーが無ければ捌く権限が無い */}
      {project.withdrawal_requests !== undefined && project.withdrawal_requests.length > 0 && (
        <Panel title={`脱退の申請 ${project.withdrawal_requests.length}件`}>
          <ul className="divide-y divide-gray-200">
            {project.withdrawal_requests.map((request) => (
              <li key={request.id} className="flex flex-wrap items-center gap-3 py-2.5">
                <span className="grow">{request.user?.name ?? "退会した人"}</span>
                <Button
                  variant="default"
                  size="sm"
                  disabled={busy}
                  onClick={() =>
                    run(
                      () => approveWithdrawal(Number(id), request.id),
                      `${request.user?.name ?? "この人"}の脱退を承認しました。`,
                    )
                  }
                >
                  承認する
                </Button>
                <Button
                  variant="ghost"
                  size="sm"
                  disabled={busy}
                  onClick={() =>
                    run(
                      () => rejectWithdrawal(Number(id), request.id),
                      `${request.user?.name ?? "この人"}の脱退を却下しました。`,
                    )
                  }
                >
                  却下する
                </Button>
              </li>
            ))}
          </ul>
          <Text size="S" color="TEXT_GREY" as="p" className="mt-2">
            承認すると、その人はこのプロジェクトのメンバーから外れます。却下すると参加が続きます。
            どちらも本人に通知は届きません。
          </Text>
        </Panel>
      )}

      {/* fixed なので、ここに書いても出る場所は変わらない。
          操作が本文のどこに属するかを読む人に示すために末尾に置く。
          Modal は portal で別の場所に描かれるので、順序に関係しない */}
      <DetailActionBar
        primary={action ?? edit}
        secondary={action === null ? undefined : (edit ?? undefined)}
      />

      {withdrawing && (
        <Modal
          title="このプロジェクトの脱退を申請しますか？"
          confirmLabel="申請する"
          busy={busy}
          onCancel={() => setWithdrawing(false)}
          onConfirm={() => run(() => requestWithdrawal(Number(id)), "脱退を申請しました。")}
        >
          <p>
            <strong>{project.title}</strong>の脱退を申請します。
            <br />
            <strong>この時点ではまだ抜けていません。</strong>
            主催者が承認すると、メンバーから外れます。
          </p>
        </Modal>
      )}

      {confirming && (
        <Modal
          title="このプロジェクトに参加しますか？"
          confirmLabel="参加する"
          busy={busy}
          onCancel={() => setConfirming(false)}
          onConfirm={join}
        >
          <p>
            <strong>{project.title}</strong>に参加します。
            <br />
            <strong>抜けるときは脱退の申請が要ります。</strong>
            主催者が承認するまでは抜けられません。
          </p>
        </Modal>
      )}
    </MemberPage>
  );
}

// 定員が null のときは無制限(spec-v2.2.md §2.3)。
// 満員を超えて参加できることは無いが、負の数は 0 に丸める
function formatRemaining(project: ProjectSummary): string {
  if (project.capacity === null) return "制限なし";
  return `${Math.max(0, project.capacity - project.participants_count)}名`;
}

// 参加中の人に出す欄。申請しているかどうかで出すものが変わる。
//
// **主催者には出さない。** 抜けると持ち主のいない企画が残るので、API も 422 で
// 弾く(docs/api-spec.md)。押せるボタンを出して怒られるより、出さない
// 状態の説明。**ボタンは持たない**（操作はバーにある）。
// 「なぜ押せないのか」「いま申請中である」は読む情報なので本文に残す
function ParticipationNote({
  project,
  isOwner,
  full,
}: {
  project: ProjectSummary;
  isOwner: boolean;
  full: boolean;
}) {
  if (isOwner) {
    return (
      <Note>
        あなたが進行役です。抜けるときは、副進行役に引き継いでから脱退を申請してください。
      </Note>
    );
  }

  if (project.current_user_joined !== true) {
    // 参加は募集中(追加募集を含む)だけ(spec-project-phases-Claude.md §2)
    if (!project.recruiting) return <Note>いまはメンバーを募集していません。</Note>;
    return full ? <Note tone="warning">定員に達しています。</Note> : null;
  }

  if (project.current_user_withdrawal_requested === true) {
    return (
      <Note tone="warning">
        脱退を申請しています。<strong>主催者が承認するまでは参加したままです。</strong>
      </Note>
    );
  }

  return <Note>このプロジェクトに参加しています。</Note>;
}

// バーの主操作。**状態ごとに1つだけ返す。**
//
//   主催者    … 何も返さない（編集が primary に昇格する）
//   申請中    … 申請を取り下げる
//   参加中    … 脱退を申請する（イベントの「参加をキャンセル」と同じ位置）
//   満員      … 「満員です」の無効ボタン
//   それ以外  … 参加する
//
// **関数にしてあるのは、null を返せるようにするため。** コンポーネントだと
// 中で null を返しても要素そのものは存在し、呼び出し側から
// 「主操作が無い」ことを判定できない（FloatArea は primaryButton が必須）
function participationAction({
  project,
  isOwner,
  full,
  busy,
  onJoin,
  onRequestWithdrawal,
  onCancelRequest,
}: {
  project: ProjectSummary;
  isOwner: boolean;
  full: boolean;
  busy: boolean;
  onJoin: () => void;
  onRequestWithdrawal: () => void;
  onCancelRequest: () => void;
}): React.ReactNode {
  if (isOwner) return null;

  if (project.current_user_joined === true) {
    if (project.current_user_withdrawal_requested === true) {
      return (
        <Button
          variant="default"
          onClick={onCancelRequest}
          disabled={busy}
          className={ACTION_BAR_BUTTON}
        >
          申請を取り下げる
        </Button>
      );
    }
    return (
      <Button
        variant="ghost"
        onClick={onRequestWithdrawal}
        disabled={busy}
        className={ACTION_BAR_BUTTON}
      >
        脱退を申請する
      </Button>
    );
  }

  // 募集していなければ参加の導線を出さない。理由は本文の ParticipationNote に出す
  if (!project.recruiting) return null;

  if (full) {
    return (
      <Button variant="primary" disabled className={ACTION_BAR_BUTTON}>
        満員です
      </Button>
    );
  }

  // 「申請」と書いていたが、承認フローは無く押した時点で参加が確定する。
  // 実態に合わせて「参加する」にする(Issue #42)
  return (
    <Button variant="primary" onClick={onJoin} disabled={busy} className={ACTION_BAR_CTA}>
      参加する
    </Button>
  );
}

function toMessage(error: unknown): string {
  return error instanceof Error ? error.message : "読み込みに失敗しました";
}
