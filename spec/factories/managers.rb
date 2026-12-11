FactoryBot.define do
  factory :manager do
    sequence(:email) { |n| "manager#{n}@example.com" }
    name { 'テストマネージャー' }
    password { 'password' }
    confirmed_at { Time.current }
  end
end
