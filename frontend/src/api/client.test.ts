import { afterEach, describe, expect, it, vi } from "vitest";
import { ApiError, apiFetch } from "./client";

// client.ts は読み込んだ時点で window.location から API の URL を組み立てる。
// テストは Node で動くので window が無い。import より先に置く(vi.hoisted は import の前に走る)
vi.hoisted(() => {
  Object.assign(globalThis, { window: { location: { protocol: "http:", hostname: "localhost" } } });
});

// エラーの形は { error: { code, message, missing? } }(docs/api-spec.md 共通仕様と §3)
function respondWith(status: number, body: unknown) {
  vi.stubGlobal(
    "fetch",
    vi.fn(async () => new Response(JSON.stringify(body), { status })),
  );
}

async function catchApiError(): Promise<ApiError> {
  try {
    await apiFetch("/api/projects/1/phase");
  } catch (error) {
    if (error instanceof ApiError) return error;
  }
  throw new Error("ApiError が投げられなかった");
}

describe("apiFetch のエラー", () => {
  afterEach(() => {
    vi.unstubAllGlobals();
  });

  it("フェーズを進めるのに足りない項目を missing に入れる", async () => {
    respondWith(422, {
      error: {
        code: "unprocessable_entity",
        message: "足りません",
        missing: ["sub_leader", "requirements"],
      },
    });

    const error = await catchApiError();

    expect(error.status).toBe(422);
    expect(error.message).toBe("足りません");
    expect(error.missing).toEqual(["sub_leader", "requirements"]);
  });

  it("missing の無いエラーでは空の配列にする", async () => {
    respondWith(403, { error: { code: "forbidden", message: "権限がありません" } });

    expect((await catchApiError()).missing).toEqual([]);
  });

  it("missing に文字列以外が混ざっていたら捨てる", async () => {
    respondWith(422, {
      error: { code: "unprocessable_entity", message: "x", missing: ["goal", 1, null] },
    });

    expect((await catchApiError()).missing).toEqual(["goal"]);
  });
});
