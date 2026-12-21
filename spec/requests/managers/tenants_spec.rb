require 'rails_helper'

RSpec.describe 'Managers::Tenants' do
  let(:manager) { create(:manager) }

  before(:each) { sign_in manager }

  describe 'DELETE /managers/tenants/:id' do
    context '受講生も管理者もいないテナントのとき' do
      let!(:tenant) { create(:tenant, name: '削除するテナント') }

      it 'テナントを削除し、一覧に戻って削除したことを伝える' do
        expect { delete managers_tenant_path(tenant) }.to change(Tenant, :count).by(-1)
        expect(response).to redirect_to(managers_tenants_url)
        expect(flash[:notice]).to eq '削除するテナントを削除しました。'
      end
    end

    context '受講生がいるテナントのとき' do
      let!(:tenant) { create(:tenant, name: '受講生のいるテナント') }

      before(:each) { create(:user, tenant: tenant) }

      it 'テナントを削除せず、一覧に戻って削除できない理由を伝える' do
        expect { delete managers_tenant_path(tenant) }.not_to change(Tenant, :count)
        expect(response).to redirect_to(managers_tenants_url)
        expect(flash[:error]).to eq ['受講生が存在しているので削除できません']
      end
    end

    context '管理者がいるテナントのとき' do
      let!(:tenant) { create(:tenant, name: '管理者のいるテナント') }

      before(:each) { create(:admin, tenant: tenant) }

      it 'テナントを削除せず、一覧に戻って削除できない理由を伝える' do
        expect { delete managers_tenant_path(tenant) }.not_to change(Tenant, :count)
        expect(response).to redirect_to(managers_tenants_url)
        expect(flash[:error]).to eq ['管理者が存在しているので削除できません']
      end
    end

    context 'コースが残っているテナントのとき' do
      let!(:tenant) { create(:tenant, name: 'コースの残るテナント') }

      before(:each) { create(:course, tenant: tenant) }

      it 'テナントを削除せず、一覧に戻って削除できない理由を伝える' do
        expect { delete managers_tenant_path(tenant) }.not_to change(Tenant, :count)
        expect(response).to redirect_to(managers_tenants_url)
        expect(flash[:error]).to eq ['コースが存在しているので削除できません']
      end
    end

    context 'カテゴリーが残っているテナントのとき' do
      let!(:tenant) { create(:tenant, name: 'カテゴリーの残るテナント') }

      before(:each) { create(:category, tenant: tenant, course: create(:course, tenant: tenant)) }

      it 'テナントを削除せず、一覧に戻ってカテゴリーが残っていることを伝える' do
        expect { delete managers_tenant_path(tenant) }.not_to change(Tenant, :count)
        expect(response).to redirect_to(managers_tenants_url)
        expect(flash[:error]).to eq ['カテゴリーが存在しているので削除できません']
      end
    end
  end
end
