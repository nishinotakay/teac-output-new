require 'rails_helper'

RSpec.describe 'Admins::Inquiries' do
  let(:admin) { create(:admin) }
  let(:hanako) { create(:user, name: '受講生はなこ') }
  let(:taro) { create(:user, name: '受講生たろう') }

  before(:each) do
    admin.confirm
    sign_in admin
  end

  describe 'GET /admins/inquiries（名前と送信日時を同時に絞り込む）' do
    before(:each) do
      create(:inquiry, user: hanako, subject: 'はなこの範囲内の問い合わせ', created_at: Time.zone.parse('2023-11-03 10:00'))
      create(:inquiry, user: hanako, subject: 'はなこの範囲外の問い合わせ', created_at: Time.zone.parse('2023-12-01 10:00'))
      create(:inquiry, user: taro, subject: 'たろうの範囲内の問い合わせ', created_at: Time.zone.parse('2023-11-03 11:00'))
    end

    it '名前と期間の両方に当てはまる問い合わせだけが出ること' do
      get admins_inquiries_path(flt_user_name: 'はなこ', flt_start: '2023-11-02', flt_finish: '2023-11-04')
      expect(response).to have_http_status(:ok)
      expect(response.body).to include('はなこの範囲内の問い合わせ')
      expect(response.body).not_to include('はなこの範囲外の問い合わせ')
      expect(response.body).not_to include('たろうの範囲内の問い合わせ')
    end
  end
end
