# Rails 8.1 の既定を1つずつ有効にするためのファイル(#340)。
# 全部を有効にしたら消して、config.load_defaults を 8.1 にする。

# order の無い関連で first・last などを呼んだら例外にする。並び順が
# 決まらないまま「最初の1件」を取ると、DB 次第で結果が変わるため。
# 全テーブルに主キーがあり、主キーで並ぶので、このアプリでは例外にならない
Rails.application.config.active_record.raise_on_missing_required_finder_order_columns = true
