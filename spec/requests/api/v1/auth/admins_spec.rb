# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'Api::V1::Auth::Admins', type: :request do
  let(:tenant_a) { create(:tenant, name: 'テナントA') }
  let(:tenant_b) { create(:tenant, name: 'テナントB') }

  describe 'POST /api/v1/admin/auth/google/login' do
    let!(:admin) { create(:admin, email: 'teacher@example.com', tenant: tenant_a) }

    before(:each) do
      allow(GoogleIdTokenVerifier).to receive(:verify!).with('valid-credential').and_return('teacher@example.com')
    end

    context '登録済みの講師がログインした場合' do
      it 'トークンと講師の情報を返す' do
        post '/api/v1/admin/auth/google/login', params: { credential: 'valid-credential' }

        expect(response).to have_http_status(:ok)
        body = JSON.parse(response.body)
        expect(JwtHelper.decode(body['token'])).to include('id' => admin.id, 'role' => 'admin')
        expect(body['admin']['email']).to eq(admin.email)
        expect(body['admin']['tenantId']).to eq(tenant_a.id.to_s)
      end
    end

    context 'Google のメールに当たる講師がいない場合' do
      before(:each) do
        allow(GoogleIdTokenVerifier).to receive(:verify!).and_return('nobody@example.com')
      end

      it '404 を返し、講師を作らない' do
        expect {
          post '/api/v1/admin/auth/google/login', params: { credential: 'valid-credential' }
        }.not_to change(Admin, :count)

        expect(response).to have_http_status(:not_found)
        expect(JSON.parse(response.body)['error']).to eq('アカウント登録をしてください')
      end
    end

    context 'ID トークンの検証に失敗した場合' do
      before(:each) do
        allow(GoogleIdTokenVerifier).to receive(:verify!).and_raise(GoogleIdTokenVerifier::InvalidTokenError)
      end

      it '401 と認証失敗のメッセージを返す' do
        post '/api/v1/admin/auth/google/login', params: { credential: 'broken-credential' }

        expect(response).to have_http_status(:unauthorized)
        body = JSON.parse(response.body)
        expect(body['error']).to eq('Google での認証に失敗しました')
        expect(body['token']).to be_nil
      end
    end

    context 'Google のメールアドレスが確認されていない場合' do
      before(:each) do
        allow(GoogleIdTokenVerifier).to receive(:verify!).and_raise(GoogleIdTokenVerifier::UnverifiedEmailError)
      end

      it '401 とメール未確認のメッセージを返す' do
        post '/api/v1/admin/auth/google/login', params: { credential: 'valid-credential' }

        expect(response).to have_http_status(:unauthorized)
        expect(JSON.parse(response.body)['error']).to eq('Google のメールアドレスが確認されていません')
      end
    end
  end

  describe 'GET /api/v1/admin/auth/me' do
    let!(:admin_a) { create(:admin, tenant: tenant_a) }
    let!(:admin_b) { create(:admin, tenant: tenant_b) }

    def token_for(admin)
      JwtHelper.encode(id: admin.id, role: 'admin')
    end

    it 'リクエストパラメータではなく、認証済み管理者自身の tenant_id を返す' do
      get '/api/v1/admin/auth/me', headers: { 'Authorization' => "Bearer #{token_for(admin_a)}" }

      expect(response).to have_http_status(:ok)
      expect(JSON.parse(response.body)['admin']['tenantId']).to eq(tenant_a.id.to_s)
    end

    it '管理者が異なればテナントの判定結果も異なる' do
      get '/api/v1/admin/auth/me', headers: { 'Authorization' => "Bearer #{token_for(admin_b)}" }

      expect(JSON.parse(response.body)['admin']['tenantId']).to eq(tenant_b.id.to_s)
    end
  end
end
