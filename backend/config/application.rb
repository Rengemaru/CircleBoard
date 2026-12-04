require_relative "boot"

require "rails"
# Pick the frameworks you want:
require "active_model/railtie"
require "active_job/railtie"
require "active_record/railtie"
# require "active_storage/engine"  # 使わない(AGENTS.md §1)
require "action_controller/railtie"
require "action_mailer/railtie"
# require "action_mailbox/engine"  # 使わない(AGENTS.md §1)
# require "action_text/engine"  # 使わない(AGENTS.md §1)
require "action_view/railtie"
# require "action_cable/engine"  # 使わない(AGENTS.md §1)
# require "rails/test_unit/railtie"

# Require the gems listed in Gemfile, including any gems
# you've limited to :test, :development, or :production.
Bundler.require(*Rails.groups)

module App
  class Application < Rails::Application
    # Initialize configuration defaults for originally generated Rails version.
    config.load_defaults 7.2

    # to_time でタイムゾーンを丸ごと残す(Rails 8.0 の既定)。8.1 ではこの振る舞いだけに
    # なり、指定しないと 8.0 で起動のたびに非推奨が出る。load_defaults は 7.2 のまま
    # 段階的に上げるので、これだけ先に決める(rails-upgrade-plan-Claude.md Phase 3、#338)
    config.active_support.to_time_preserves_timezone = :zone

    # Please, add to the `ignore` list any other `lib` subdirectories that do
    # not contain `.rb` files, or that should not be reloaded or eager loaded.
    # Common ones are `templates`, `generators`, or `middleware`, for example.
    config.autoload_lib(ignore: %w[assets tasks])

    # Configuration for the application, engines, and railties goes here.
    #
    # These settings can be overridden in specific environments using the files
    # in config/environments, which are processed later.
    #
    # config.time_zone = "Central Time (US & Canada)"
    # config.eager_load_paths << Rails.root.join("extras")

    # Only loads a smaller set of middleware suitable for API only apps.
    # Middleware like session, flash, cookies can be added back manually.
    # Skip views, helpers and assets when generating a new resource.
    config.api_only = true

    # 注目スコアは「開催までの日数」を日単位で数える(spec-v2.2.md §3)。
    # UTC のままだと JST の 00:00〜09:00 に始まるイベントで日数が1日ずれる。
    # cron(whenever)の起動時刻もサーバーのタイムゾーンに依存するため、
    # アプリ層の時刻を日本時間に揃える。
    # DBへの保存は UTC のまま(Rails の既定)。読み書きの境界で変換される
    config.time_zone = "Tokyo"

    # 検証エラーの文言を日本語で返す(Issue #176)。部員が読むのは日本語の
    # 画面なので、"Bio is too long" がそのまま出ると何を直せばよいか分からない。
    # 訳文は config/locales/ja.yml に自分で置いている(rails-i18n は入れない)
    config.i18n.default_locale = :ja
    config.i18n.available_locales = [ :ja, :en ]

    # HTTPSを強制するか(spec-v2.2.md §7.5 A-1/A-2)。**本番は既定で true。**
    # 切るときだけ FORCE_SSL=false を明示する。
    #
    # ここに1つだけ置いているのは、**HTTPSの強制と Cookie の secure を
    # 別々に書かせないため。** 片方だけ true になると、Cookie は https でしか
    # 送られないのにサーバーは http で待つ(またはその逆)という状態になり、
    # ログインだけが通らない。症状が認証のコードに見えるので原因を探しづらい。
    #
    # 切る必要があるのは、ドメインを取るまでの間 IP 直打ち(http)で動かす期間。
    # 証明書が無いホストで強制すると https へ飛ばされた先でブラウザが警告を出し、
    # 画面まで辿り着けない。ドメインを設定したら .env.production から外す。
    config.x.force_ssl = Rails.env.production? && ENV.fetch("FORCE_SSL", "true") == "true"

    # APIモードは session / cookie ミドルウェアを読み込まないので手で戻す。
    # 認証はサーバー側セッション + HttpOnly Cookie で行う(docs/api-spec.md §0)。
    # トークンをJSから触れる場所に置かないため、この方式を選んでいる。
    config.middleware.use ActionDispatch::Cookies
    config.session_store :cookie_store,
                         key: "_circleboard_session",
                         httponly: true,      # JSから読めない = XSSで盗まれない
                         same_site: :lax,
                         secure: config.x.force_ssl
    config.middleware.use config.session_store, config.session_options

    # コンテナのログを docker compose logs で読めるようにする。
    # development の既定は log/development.log への出力で、コンテナ外から見えない。
    if ENV["RAILS_LOG_TO_STDOUT"].present?
      config.logger = ActiveSupport::Logger.new($stdout)
      config.logger.formatter = config.log_formatter
    end
  end
end
