import { describe, expect, it } from "vitest";
import { FLYER_MAX_BYTES, fitWithin, shrinkToLimit, type Size } from "./flyerImage";

describe("fitWithin", () => {
  it("長辺を1600pxに収め、縦横の比は保つ", () => {
    expect(fitWithin({ width: 4000, height: 3000 })).toEqual({ width: 1600, height: 1200 });
    expect(fitWithin({ width: 1080, height: 1920 })).toEqual({ width: 900, height: 1600 });
  });

  it("もともと小さい画像は大きくしない", () => {
    expect(fitWithin({ width: 800, height: 600 })).toEqual({ width: 800, height: 600 });
  });
});

// 「面積 × 画質」に比例した大きさを名乗る偽物の描き直し。
// 本物の Blob を作ると、大きい値でテストしたときに中身のバイト列まで確保してしまう
function fakeEncoder(bytesPerPixel: number) {
  const calls: { size: Size; quality: number }[] = [];
  const encode = async (size: Size, quality: number) => {
    calls.push({ size, quality });
    return { size: Math.round(size.width * size.height * bytesPerPixel * quality) } as Blob;
  };
  return { encode, calls };
}

describe("shrinkToLimit", () => {
  it("最初の画質で収まれば、そのまま返す", async () => {
    const { encode, calls } = fakeEncoder(0.1);

    const blob = await shrinkToLimit({ width: 1600, height: 1200 }, encode);

    expect(blob.size).toBeLessThanOrEqual(FLYER_MAX_BYTES);
    expect(calls).toHaveLength(1);
  });

  it("収まるまで画質を下げてから、大きさを縮める", async () => {
    const { encode, calls } = fakeEncoder(0.5);

    const blob = await shrinkToLimit({ width: 1600, height: 1200 }, encode);

    expect(blob.size).toBeLessThanOrEqual(FLYER_MAX_BYTES);
    // 1600×1200 では 0.6 まで下げても収まらず、8割の大きさで描き直している
    expect(calls.slice(0, 4).map((call) => call.quality)).toEqual([0.9, 0.8, 0.7, 0.6]);
    expect(calls[4].size).toEqual({ width: 1280, height: 960 });
  });

  it("どこまで縮めても収まらなければ、理由を添えて失敗する", async () => {
    const { encode } = fakeEncoder(1000);

    await expect(shrinkToLimit({ width: 1600, height: 1200 }, encode)).rejects.toThrow(
      "500KB以下に縮められませんでした",
    );
  });
});
