FactoryBot.define do
  factory :project_participation do
    association :project
    association :user
  end
end
