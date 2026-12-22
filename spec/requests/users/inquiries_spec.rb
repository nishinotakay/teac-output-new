require 'rails_helper'

RSpec.describe 'Users::Inquiries' do
  let(:hanako) { create(:user, name: '受講生はなこ') }
  let(:taro) { create(:user, name: '受講生たろう') }

  before(:each) do
    hanako.confirm
    sign_in hanako
  end

  describe 'GET /users/inquiries' do
    it '自分の問い合わせだけが出て、他の受講生の問い合わせは出ないこと' do
      create(:inquiry, user: hanako, subject: 'はなこの問い合わせ')
      create(:inquiry, user: taro, subject: 'たろうの問い合わせ')
      get users_inquiries_path
      expect(response).to have_http_status(:ok)
      expect(response.body).to include('はなこの問い合わせ')
      expect(response.body).not_to include('たろうの問い合わせ')
    end
  end
end
