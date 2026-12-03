// チラシの画像をブラウザで縮める(docs/features/spec-event-flyer-Claude.md §1・§5)。
//
// 長辺1600px・500KB以下にしてから送る。描き直すので、撮影場所などの情報(EXIF)は残らない。
// 出す形式は JPEG にそろえる。どのブラウザでも画質を指定して縮められ、
// チラシは写真や色面が多く、PNG のままだと 500KB に収まらないことが多いため。
//
// 縮め方の決め方(fitWithin・shrinkToLimit)は、canvas を使わない純粋な関数にして
// テストできるようにしてある。canvas を触るのは shrinkFlyer だけ

export const FLYER_MAX_SIDE = 1600;
// サーバーと同じ上限(backend の EventFlyer::MAX_BYTE_SIZE)
export const FLYER_MAX_BYTES = 500 * 1024;

export type Size = { width: number; height: number };

// 長辺を maxSide に収める。もともと小さい画像は大きくしない
export function fitWithin(size: Size, maxSide: number = FLYER_MAX_SIDE): Size {
  const scale = Math.min(1, maxSide / Math.max(size.width, size.height));
  return { width: Math.round(size.width * scale), height: Math.round(size.height * scale) };
}

// 上限を下回るまで、まず画質を下げ、それでも足りなければ大きさを8割ずつ縮める。
// 画質を先に下げるのは、チラシの文字が読める大きさをできるだけ残したいため。
// encode は「この大きさと画質で描き直した Blob」を返す関数(テストでは偽物を渡す)
const QUALITIES = [0.9, 0.8, 0.7, 0.6];
const MIN_SIDE = 400;

export async function shrinkToLimit(
  size: Size,
  encode: (size: Size, quality: number) => Promise<Blob>,
  limit: number = FLYER_MAX_BYTES,
): Promise<Blob> {
  let current = fitWithin(size);
  for (;;) {
    for (const quality of QUALITIES) {
      const blob = await encode(current, quality);
      if (blob.size <= limit) return blob;
    }
    if (Math.max(current.width, current.height) <= MIN_SIDE) {
      throw new Error("画像を500KB以下に縮められませんでした。別の画像を選んでください");
    }
    current = { width: Math.round(current.width * 0.8), height: Math.round(current.height * 0.8) };
  }
}

export async function shrinkFlyer(file: File): Promise<Blob> {
  const bitmap = await createImageBitmap(file);
  try {
    return await shrinkToLimit({ width: bitmap.width, height: bitmap.height }, (size, quality) =>
      drawAsJpeg(bitmap, size, quality),
    );
  } finally {
    bitmap.close();
  }
}

function drawAsJpeg(bitmap: ImageBitmap, size: Size, quality: number): Promise<Blob> {
  const canvas = document.createElement("canvas");
  canvas.width = size.width;
  canvas.height = size.height;
  const context = canvas.getContext("2d");
  if (context === null) return Promise.reject(new Error("画像を描けませんでした"));
  // 透明な部分が黒くならないよう、白で塗ってから描く(JPEG は透明を持てない)
  context.fillStyle = "#fff";
  context.fillRect(0, 0, size.width, size.height);
  context.drawImage(bitmap, 0, 0, size.width, size.height);

  return new Promise((resolve, reject) => {
    canvas.toBlob(
      (blob) => (blob === null ? reject(new Error("画像を描けませんでした")) : resolve(blob)),
      "image/jpeg",
      quality,
    );
  });
}
