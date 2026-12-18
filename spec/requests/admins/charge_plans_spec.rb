require 'rails_helper'

RSpec.describe 'Admins::ChargePlans' do
  let(:admin) { create(:admin) }

  before(:each) do
    admin.confirm
    sign_in admin
  end

  describe 'POST /admins/charge_plans/confirm' do
    it '一括払いで参加人数が空なら、入力画面に留まり理由が出ること' do
      post confirm_admins_charge_plans_path, params: { charge_plan: { price: 1000, quantity: '', charge_type: '一括払い', amount: 0 } }
      expect(response).to have_http_status(:ok)
      expect(response.body).to include('参加人数を入力してください')
      expect(response.body).to include('確認画面へ')
    end

    it '一括払いで受講料金と参加人数があれば、確認画面に合計金額が出ること' do
      post confirm_admins_charge_plans_path, params: { charge_plan: { price: 1000, quantity: 10, charge_type: '一括払い', amount: 10_000 } }
      expect(response).to have_http_status(:ok)
      expect(response.body).to include('合計金額: 10000円')
    end
  end

  describe 'PATCH /admins/charge_plans/:id' do
    let!(:charge_plan) { ChargePlan.create!(admin: admin, price: 1000, quantity: 10, amount: 10_000, charge_type: '一括払い') }

    it '一括払いで参加人数を空にすると、保存されず理由が出ること' do
      patch admins_charge_plan_path(charge_plan), params: { charge_plan: { price: 1000, quantity: '', charge_type: '一括払い', amount: 0 } }
      expect(response.body).to include('参加人数を入力してください')
      expect(charge_plan.reload.quantity).to eq(10)
    end
  end
end
