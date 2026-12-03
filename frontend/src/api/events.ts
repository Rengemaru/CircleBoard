import { apiFetch } from "./client";
import type { EventDetail, EventSummary } from "../types/event";

type Options = {
  // トップページの「注目イベント」枠だけがスコア順を使う。
  // 一覧(/events)は既定の日付順
  sort?: "spotlight";
  // 複数指定は OR。空配列は「絞り込まない」
  tagIds?: number[];
  // 企画名の部分一致。空文字は「絞り込まない」
  q?: string;
};

export async function fetchEvents(options: Options = {}): Promise<EventSummary[]> {
  const query = new URLSearchParams();
  if (options.sort !== undefined) query.set("sort", options.sort);
  if (options.tagIds !== undefined && options.tagIds.length > 0) {
    query.set("tag_ids", options.tagIds.join(","));
  }

  if (options.q !== undefined && options.q.trim() !== "") query.set("q", options.q.trim());

  const suffix = query.toString() === "" ? "" : `?${query.toString()}`;
  const data = await apiFetch<{ events: EventSummary[] }>(`/api/events${suffix}`);
  return data.events;
}

// チラシの画像(docs/api-spec.md §2「イベントのチラシ」)。
// 本文に画像のバイト列をそのまま送る。形式はサーバーが中身で見分けるので、
// Content-Type は目安として付けるだけ。どちらも更新後のイベントの詳細が返る
export async function uploadFlyer(eventId: number, image: Blob): Promise<EventDetail> {
  return apiFetch<EventDetail>(`/api/events/${eventId}/flyer`, {
    method: "PUT",
    body: image,
    headers: { "Content-Type": image.type || "application/octet-stream" },
  });
}

export async function deleteFlyer(eventId: number): Promise<EventDetail> {
  return apiFetch<EventDetail>(`/api/events/${eventId}/flyer`, { method: "DELETE" });
}
