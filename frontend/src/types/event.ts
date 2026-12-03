// APIレスポンスの型。JSONキーは snake_case のまま扱う(AGENTS.md §4)。
// フロントで camelCase に変換しない。変換層を挟むと、APIの実物と
// 画面のコードを突き合わせるときに毎回頭の中で読み替えが要る。

export type Tag = {
  id: number;
  name: string;
};

// 参加者・主催のカードに出す1人分(backend の UserCardSerializer)。
// ログイン時のみサーバーが返す。role や email は含まれない
export type UserCard = {
  id: number;
  name: string;
  department: string | null;
  pronouns: string | null;
};

// 型名を Event にすると DOM の組み込み型 Event を隠してしまうため避けている。
export type EventSummary = {
  id: number;
  title: string;
  description: string;
  location: string;
  starts_at: string;
  capacity: number | null;
  participants_count: number;
  status: "recruiting" | "completed";
  // トップページの📌バッジに使う。spotlight_score は公開されない
  pinned: boolean;
  external_url: string | null;
  tags: Tag[];
  // チラシの画像の URL(API からの相対パス。無ければ null)と、サイネージでの一言
  // (docs/features/spec-event-flyer-Claude.md)。画像は apiUrl() で絶対 URL にして使う
  flyer_url: string | null;
  signage_message: string | null;
  // owner と current_user_joined はログイン時のみサーバーが返す。
  // 未ログインではキーごと存在しない(docs/spec-v2.2.md §4.2)。
  // 省略可能であることを型でも表す
  owner?: UserCard;
  current_user_joined?: boolean;
};

// 詳細API。一覧と同じ EventSerializer が detail: true で返す形。
// participants だけは詳細にしか無い。名前の並びは一覧の1行に入れるものではない
export type EventDetail = EventSummary & {
  participants?: UserCard[];
};
