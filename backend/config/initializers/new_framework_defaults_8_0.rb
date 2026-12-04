# Rails 8.0 の既定を1つずつ有効にするためのファイル(#340)。
# 全部を有効にしたら消して、config.load_defaults を 8.0 にする。
#
# to_time_preserves_timezone は 8.1 で設定ごと非推奨になったので、ここには置かない

# If-Modified-Since と If-None-Match が両方来たら、If-None-Match だけで判定する
# (RFC 7232 §6)。このアプリは ETag も Last-Modified も出していないので、動きは変わらない
Rails.application.config.action_dispatch.strict_freshness = true

# 正規表現の照合を1秒で打ち切る(ReDoS 対策)。このアプリの正規表現は
# CORS のプライベートIPの判定など短いものだけで、1秒に届くことはない
Regexp.timeout = 1
