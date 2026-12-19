require 'rails_helper'

RSpec.describe 'マネージャーのログアウト' do
  let(:manager) do
    Manager.create!(
      name: 'マネージャー', email: 'manager@example.com', password: 'password',
      password_confirmation: 'password', confirmed_at: Time.current
    )
  end

  it 'ログアウトするとマネージャーのログイン画面に戻る' do
    sign_in manager
    delete destroy_manager_session_path
    expect(response).to redirect_to new_manager_session_path
  end
end
