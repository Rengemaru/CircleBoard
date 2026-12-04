FactoryBot.define do
  factory :project do
    sequence(:title) { |n| "テストプロジェクト#{n}" }
    description { "説明" }
    phase { :recruiting }
    # 募集フェーズなら募集中にしておく。ほかのフェーズは募集していない状態から始める
    # (追加募集を確かめたいテストで recruiting_since を渡す)
    recruiting_since { phase.to_s == "recruiting" ? Time.current : nil }
    association :owner, factory: :user
    # 募集に出しているプロジェクトなら埋まっている項目(spec-project-phases-Claude.md §1)。
    # 空だと要対応の「次にやること」が出るので、空を確かめたいテストで nil を渡す
    goal { "部室の予約アプリ" }
    ends_on { Date.current + 90 }
    weekly_hours { 3 }
    contact_method { "Discord の #project" }
  end
end
