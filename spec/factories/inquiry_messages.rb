FactoryBot.define do
  factory :inquiry_message do
    inquiry
    sender { inquiry.user }
    content { 'メッセージ' }
  end
end
