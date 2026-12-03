import { useCallback, useEffect, useState } from "react";
import { TagChip } from "../components/TagChip";
import { Link, useLocation, useParams } from "react-router-dom";
import { DefinitionList, DefinitionListItem, Text, TextLink } from "smarthr-ui";
import { MemberPage } from "../components/MemberPage";
import { UserCard } from "../components/UserCard";
import { SessionUnavailable } from "../components/SessionUnavailable";
import { Badge } from "../components/ui/Badge";
import { Button } from "../components/ui/Button";
import { LinkButton } from "../components/ui/LinkButton";
import { Chip } from "../components/ui/Chip";
import { Note } from "../components/ui/Note";
import { PageHeading } from "../components/ui/PageHeading";
import { Panel } from "../components/ui/Panel";
import { PostDescription } from "../components/PostDescription";
import { DetailActionBar } from "../components/DetailActionBar";
import { ACTION_BAR_BUTTON, ACTION_BAR_CTA } from "../components/actionBarButton";
import { apiFetch, apiUrl } from "../api/client";
import { useCurrentUser } from "../hooks/useCurrentUser";
import { useFlash } from "../lib/flash";
import { formatCountdown } from "../lib/countdown";
import { loginPathFrom } from "../lib/redirectTo";
import type { EventDetail } from "../types/event";

// イベント詳細(wireframes/wireframe-member.html ③)。ゲスト可だが表示内容が変わる。
//
// owner と participants は**サーバーがキーごと落とす**。CSSで隠すのは不可
// (AGENTS.md §3-2)。ここでは「キーが無い＝見せてよい情報ではない」として扱う。
// イベント名が分かるまでの画面名。どの分岐でも PageHeading を通さないと
// document.title が書き換わらず、SPA では前の画面のタブ名が残る
// (PR #135、Issue #185)
const FALLBACK_TITLE = "イベント";

export function EventDetailPage() {
  const { id } = useParams();
  // ログイン後にこのイベントへ戻すため(Issue #37)。
  // participationAction はフックを使わない純関数にしてあるので、ここで取る
  const location = useLocation();
  const session = useCurrentUser();
  const { user, loading: sessionLoading, failed } = session;
  const flash = useFlash();
  const [event, setEvent] = useState<EventDetail | null>(null);
  const [error, setError] = useState<string | null>(null);
  const [busy, setBusy] = useState(false);

  // 再読み込みに成功したらエラーを消す。消さないと、通信が直ったあとも
  // 赤い帯が残り続け、失敗したのか成功したのかが判別できない(Issue #44)
  const load = useCallback(() => {
    apiFetch<EventDetail>(`/api/events/${id}`)
      .then((result) => {
        setEvent(result);
        setError(null);
      })
      .catch((e: unknown) => setError(toMessage(e)));
  }, [id]);

  useEffect(() => {
    load();
  }, [load]);

  async function join() {
    setBusy(true);
    setError(null);
    try {
      await apiFetch<unknown>(`/api/events/${id}/participation`, { method: "POST" });
      load();
    } catch (e: unknown) {
      setError(toMessage(e));
    } finally {
      setBusy(false);
    }
  }

  async function cancel() {
    setBusy(true);
    setError(null);
    try {
      await apiFetch<void>(`/api/events/${id}/participation`, { method: "DELETE" });
      load();
    } catch (e: unknown) {
      setError(toMessage(e));
    } finally {
      setBusy(false);
    }
  }

  if (error !== null && event === null) {
    return (
      <MemberPage session={session}>
        <PageHeading title={FALLBACK_TITLE} />
        <Note tone="danger">{error}</Note>
      </MemberPage>
    );
  }
  if (event === null) {
    return (
      <MemberPage session={session}>
        <PageHeading title={FALLBACK_TITLE} />
        <Text size="S" color="TEXT_GREY">
          読み込み中…
        </Text>
      </MemberPage>
    );
  }

  const full = event.capacity !== null && event.participants_count >= event.capacity;
  // owner 本人か管理者だけが編集できる(docs/api-spec.md §2)。
  // owner キーは未ログインには返らないので、比較の前に存在を見る
  const canEdit = user !== null && (user.role === "admin" || (event.owner?.id ?? null) === user.id);
  // 主催者は参加表明できない(Issue #307)。サーバーが422で弾くので、
  // ここで出さないのは表示の話(AGENTS.md §3-2)
  const isOwner = user !== null && (event.owner?.id ?? null) === user.id;

  // **主操作が無いときは編集を primary に昇格させる。** 主催者にとっては
  // 編集がこの画面の主操作で、参加の導線は出さない(Issue #307)
  const action = participationAction({
    event,
    loginPath: loginPathFrom(location.pathname + location.search),
    sessionLoading,
    sessionFailed: failed,
    loggedIn: user !== null,
    isOwner,
    full,
    busy,
    onJoin: join,
    onCancel: cancel,
  });
  const edit = canEdit ? (
    <LinkButton to={`/events/${event.id}/edit`} variant="default" className={ACTION_BAR_BUTTON}>
      編集
    </LinkButton>
  ) : null;

  return (
    <MemberPage session={session}>
      <div className="mb-3">
        <TextLink elementAs={Link} to="/events" size="XS">
          ← イベント一覧
        </TextLink>
      </div>

      {/* 作成直後だけ出す。画面が変わるだけでは「作られた」と言い切れない */}
      {flash !== null && <Note tone="success">{flash}</Note>}

      <Panel>
        <div className="flex flex-wrap items-center gap-2">
          <Badge tone={event.status === "recruiting" ? "recruiting" : "completed"}>
            {event.status === "recruiting" ? "募集中" : "終了"}
          </Badge>
          {event.pinned && <Chip>📌 ピン留め</Chip>}
          {event.tags.map((tag) => (
            <TagChip key={tag.id} name={tag.name} />
          ))}
        </div>

        {/* PageHeading を通すとタブにもイベント名が出る。
            同じイベントのタブを2枚開いても見分けられる */}
        <PageHeading title={event.title} className="mt-2.5" size="XL" />
        {/* 開催の近さがこの画面で一番効く情報なので、見出しの直下に大きく置く */}
        <p className="mt-1 text-lg font-bold text-gray-700">{formatCountdown(event.starts_at)}</p>

        {/* 「いつ・どこで・あと何枠」は関連する3つなので横に並べる。
            縦に積むと、行き先を決めるのに必要な情報が縦長に散る
            (SmartHR「関連性のある項目は横に並べて関連性を伝える」) */}
        <DefinitionList className="mt-4 border-t border-gray-200 pt-4">
          <DefinitionListItem term="開催日時" maxColumns={3}>
            {formatDateTime(event.starts_at)}
          </DefinitionListItem>
          <DefinitionListItem term="開催場所" maxColumns={3}>
            {event.location}
          </DefinitionListItem>
          {/* 定員なしのときに「残り null枠」と出さない */}
          <DefinitionListItem term="残り枠" maxColumns={3}>
            {formatRemaining(event)}
          </DefinitionListItem>
        </DefinitionList>

        {/* 外部リンクは任意。connpass や申し込みフォームへ飛ばす。
            外部サイトなので新しいタブで開く */}
        {event.external_url !== null && event.external_url !== "" && (
          <p className="mt-3">
            <TextLink href={event.external_url} target="_blank" rel="noreferrer noopener" size="S">
              関連リンクを開く
            </TextLink>
          </p>
        )}
      </Panel>

      {/* チラシは概要の上に出す。未ログインでも見える(docs/features/spec-event-flyer-Claude.md §5) */}
      {event.flyer_url !== null && (
        <Panel>
          <img
            src={apiUrl(event.flyer_url)}
            alt={`${event.title}のチラシ`}
            className="mx-auto max-h-[70vh] w-auto rounded"
          />
        </Panel>
      )}

      <PostDescription source={event.description} />

      <Panel
        title={`参加者 ${event.participants_count}${
          event.capacity !== null ? ` / ${event.capacity}` : ""
        }名`}
      >
        {/* participants キーが無い＝未ログイン。サーバーが落としている */}
        {event.participants === undefined ? (
          <Note>参加者一覧はログインすると表示されます。</Note>
        ) : event.participants.length === 0 ? (
          <p className="text-[13px] text-gray-500">まだ参加者がいません。</p>
        ) : (
          // 1人ずつカードにする。名前だけが並んでいると、誰がいるのかを
          // 見に来た人に手がかりが何も無い(Issue #214)
          <ul className="flex flex-wrap gap-2">
            {event.participants.map((p) => (
              <li key={p.id}>
                <UserCard user={p} />
              </li>
            ))}
          </ul>
        )}
      </Panel>

      {/* owner キーが無い＝未ログイン。実名がインターネットに公開されるのを避ける */}
      {event.owner !== undefined && event.owner !== null && (
        <Panel title="主催">
          <UserCard user={event.owner} />
        </Panel>
      )}

      {error !== null && <Note tone="danger">{error}</Note>}

      {/* 通信に失敗したときだけは本文に出す。バーに入れるものではない */}
      {failed && <SessionUnavailable />}

      {/* fixed なので、ここに書いても出る場所は変わらない。
          操作が本文のどこに属するかを読む人に示すために末尾に置く */}
      <DetailActionBar
        primary={action ?? edit}
        secondary={action === null ? undefined : (edit ?? undefined)}
      />
    </MemberPage>
  );
}

// バーの主操作。**状態ごとに1つだけ返す。** 表にすると次のとおり。
//
//   確認中          … 何も出さない（ログイン済みの人に未ログインと言わない）
//   通信に失敗      … 何も出さない（本文に SessionUnavailable を出している）
//   未ログイン      … ログインして参加（押すと戻ってくる。Issue #37）
//   主催者          … 編集だけ。参加表明はできない（Issue #307）
//   終了            … 「終了しました」の無効ボタン
//   参加済み        … 参加をキャンセル
//   満員            … 「満員です」の無効ボタン
//   それ以外        … 参加する
//
// **無効ボタンにしたのは、消すと「なぜ押せないのか」が分からなくなるため**
// (オーナー決定 2026-09-13)。色は smarthr-ui の標準どおりグレー。
//
// **コンポーネントではなく関数にしてある。** JSX として渡すと、中で null を
// 返しても「要素そのもの」は存在するので、呼び出し側から「主操作が無い」ことを
// 判定できない。FloatArea は primaryButton が必須なので、そこを見分ける必要がある。
// フックを使わない形にするため、ログインの戻り先は引数で受ける
function participationAction({
  event,
  loginPath,
  sessionLoading,
  sessionFailed,
  loggedIn,
  isOwner,
  full,
  busy,
  onJoin,
  onCancel,
}: {
  event: EventDetail;
  loginPath: string;
  sessionLoading: boolean;
  sessionFailed: boolean;
  loggedIn: boolean;
  isOwner: boolean;
  full: boolean;
  busy: boolean;
  onJoin: () => void;
  onCancel: () => void;
}): React.ReactNode {
  if (sessionLoading || sessionFailed) return null;

  if (!loggedIn) {
    return (
      <LinkButton to={loginPath} variant="primary" className={ACTION_BAR_CTA}>
        ログインして参加
      </LinkButton>
    );
  }

  // 主催者には参加の導線を出さない。編集は secondary に出ている
  if (isOwner) return null;

  if (event.status === "completed") {
    return (
      <Button variant="primary" disabled className={ACTION_BAR_BUTTON}>
        終了しました
      </Button>
    );
  }

  // 参加済みなら満員でもキャンセルできる。判定の順番が効いている
  if (event.current_user_joined === true) {
    return (
      <Button
        variant="ghost"
        onClick={onCancel}
        busy={busy}
        busyLabel="キャンセル中…"
        className={ACTION_BAR_BUTTON}
      >
        参加をキャンセル
      </Button>
    );
  }

  if (full) {
    return (
      <Button variant="primary" disabled className={ACTION_BAR_BUTTON}>
        満員です
      </Button>
    );
  }

  return (
    <Button
      variant="primary"
      onClick={onJoin}
      busy={busy}
      busyLabel="参加中…"
      className={ACTION_BAR_CTA}
    >
      参加する
    </Button>
  );
}

// 定員が null のときは無制限(spec-v2.2.md §2.2)。
// 満員を超えて参加できることは無いが、キャンセル前提の数え方にしないため
// 負の数は 0 に丸める
function formatRemaining(event: EventDetail): string {
  if (event.capacity === null) return "制限なし";
  return `${Math.max(0, event.capacity - event.participants_count)}名`;
}

function formatDateTime(value: string): string {
  return new Intl.DateTimeFormat("ja-JP", {
    year: "numeric",
    month: "numeric",
    day: "numeric",
    weekday: "short",
    hour: "2-digit",
    minute: "2-digit",
  }).format(new Date(value));
}

function toMessage(error: unknown): string {
  return error instanceof Error ? error.message : "読み込みに失敗しました";
}
