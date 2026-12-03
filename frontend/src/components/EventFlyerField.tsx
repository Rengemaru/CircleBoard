import { useEffect, useMemo, useState } from "react";
import { FormControl, StatusLabel, Text } from "smarthr-ui";
import { Button } from "./ui/Button";
import { Note } from "./ui/Note";
import { apiUrl } from "../api/client";
import { shrinkFlyer } from "../lib/flyerImage";

// イベントのチラシの画像の欄(docs/features/spec-event-flyer-Claude.md §5)。
//
// 選んだ画像はその場でブラウザで縮め、縮めた結果を見本として出す。
// 送るのはイベントを保存したあと(作成画面が uploadFlyer を呼ぶ)。
// 未ログインの人にも見える画像なので、個人情報を載せないよう欄の下に書く
export type FlyerChange = { kind: "keep" } | { kind: "replace"; image: Blob } | { kind: "remove" };

type Props = {
  // 今載っている画像の URL(API からの相対パス)。無ければ null
  currentUrl: string | null;
  change: FlyerChange;
  onChange: (change: FlyerChange) => void;
};

export function EventFlyerField({ currentUrl, change, onChange }: Props) {
  const [shrinking, setShrinking] = useState(false);
  const [error, setError] = useState<string | null>(null);
  // 見本の object URL。差し替えたり画面を離れたりしたら手放す
  const previewUrl = useMemo(
    () => (change.kind === "replace" ? URL.createObjectURL(change.image) : null),
    [change],
  );
  useEffect(() => {
    return () => {
      if (previewUrl !== null) URL.revokeObjectURL(previewUrl);
    };
  }, [previewUrl]);

  async function select(file: File | undefined) {
    if (file === undefined) return;
    setShrinking(true);
    setError(null);
    try {
      onChange({ kind: "replace", image: await shrinkFlyer(file) });
    } catch (e: unknown) {
      setError(e instanceof Error ? e.message : "画像を読み込めませんでした");
    } finally {
      setShrinking(false);
    }
  }

  const shown =
    change.kind === "replace"
      ? previewUrl
      : change.kind === "keep" && currentUrl !== null
        ? apiUrl(currentUrl)
        : null;

  return (
    <FormControl
      label="チラシの画像"
      statusLabels={<StatusLabel type="grey">任意</StatusLabel>}
      helpMessage="JPEG・PNG・WebP。長辺1600px・500KB以下に縮めて載せます。1枚まで"
    >
      <div className="flex flex-col gap-2">
        <Note tone="warning">
          チラシは未ログインの人にも見えます。顔写真や連絡先など、個人情報を載せないでください。
        </Note>
        {error !== null && <Note tone="danger">{error}</Note>}
        {shown !== null && (
          <img
            src={shown}
            alt="チラシの見本"
            className="max-h-64 w-fit rounded border border-gray-200"
          />
        )}
        <div className="flex flex-wrap items-center gap-2">
          <input
            type="file"
            accept="image/jpeg,image/png,image/webp"
            disabled={shrinking}
            onChange={(e) => select(e.target.files?.[0])}
            className="text-[13px]"
          />
          {shrinking && (
            <Text size="S" color="TEXT_GREY">
              縮めています…
            </Text>
          )}
          {change.kind === "keep" && currentUrl !== null && (
            <Button variant="ghost" size="sm" onClick={() => onChange({ kind: "remove" })}>
              チラシを外す
            </Button>
          )}
          {change.kind !== "keep" && (
            <Button variant="ghost" size="sm" onClick={() => onChange({ kind: "keep" })}>
              元に戻す
            </Button>
          )}
        </div>
        {change.kind === "remove" && (
          <Text size="S" color="TEXT_GREY">
            保存するとチラシを外します。
          </Text>
        )}
      </div>
    </FormControl>
  );
}
