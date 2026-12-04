# Rails 8.1 の既定を1つずつ有効にするためのファイル(#340)。
# 全部を有効にしたら消して、config.load_defaults を 8.1 にする。

# order の無い関連で first・last などを呼んだら例外にする。並び順が
# 決まらないまま「最初の1件」を取ると、DB 次第で結果が変わるため。
# 全テーブルに主キーがあり、主キーで並ぶので、このアプリでは例外にならない
Rails.application.config.active_record.raise_on_missing_required_finder_order_columns = true

# redirect_to に "users" のような相対パスを渡したら例外にする(オープンリダイレクト対策)。
# API モードでリダイレクトを返していない(redirect_to を使っていない)ので、動きは変わらない
Rails.application.config.action_controller.action_on_path_relative_redirect = :raise

# Action View の2つ。画面は React が描くので、Rails のビューはメールの
# レイアウトしかなく(メールは送っていない)、動きは変わらない。
# render_tracker: 部分テンプレートの依存を正規表現でなく Ruby の構文解析で調べる
# remove_hidden_field_autocomplete: hidden の input に autocomplete="off" を付けない
Rails.application.config.action_view.render_tracker = :ruby
Rails.application.config.action_view.remove_hidden_field_autocomplete = true

# YJIT(Ruby の JIT)を本番だけで使う。開発・テストはコードの読み直しや
# モックでメソッドを定義し直すことが多く、YJIT で速くならないため。
# 本番は 7.2 の既定のまま有効
Rails.application.config.yjit = !Rails.env.local?

# 残りの2つは、JSON のレスポンスのバイト列が変わるので、オーナーの判断を待っている
# (AGENTS.md §3-1、#340)。今は < > & と U+2028/U+2029 を < などにエスケープしている。
# 8.1 で escape_json_responses = true と明示するのは非推奨(8.2 で効かなくなる)なので、
# load_defaults を 8.1 にするときは、エスケープしない方に合わせることになる。
#
# Rails.application.config.action_controller.escape_json_responses = false
# Rails.application.config.active_support.escape_js_separators_in_json = false
