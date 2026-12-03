FactoryBot.define do
  factory :project do
    sequence(:title) { |n| "テストプロジェクト#{n}" }
    description { "説明" }
    status { :recruiting }
    association :owner, factory: :user
    # 募集に出しているプロジェクトなら埋まっている項目(spec-project-phases-Claude.md §1)。
    # 空だと要対応の「次にやること」が出るので、空を確かめたいテストで nil を渡す
    goal { "部室の予約アプリ" }
    ends_on { Date.current + 90 }
    weekly_hours { 3 }
    contact_method { "Discord の #project" }
  end
end
