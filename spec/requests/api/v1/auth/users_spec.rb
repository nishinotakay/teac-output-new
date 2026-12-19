# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'Api::V1::Auth::Users', type: :request do
  let(:tenant_a) { create(:tenant, name: 'テナントA') }
  let(:tenant_b) { create(:tenant, name: 'テナントB') }
  # signup はまだ プロアカ を選択させる導線がないため、システムに存在する最初の Proaka に自動で紐付く。
  # 本番では db:seed で必ず1件存在する前提。
  let!(:default_proaka) { create(:proaka, name: 'プロアカ1') }

  describe 'POST /api/v1/auth/login' do
    let!(:user) { create(:user, email: 'taro@example.com', password: 'password', tenant: tenant_a) }

    context '自分の所属テナントでログインした場合' do
      it 'トークンとユーザー情報を返す' do
        post '/api/v1/auth/login', params: { email: user.email, password: 'password', tenant_id: tenant_a.id }

        expect(response).to have_http_status(:ok)
        body = JSON.parse(response.body)
        expect(body['token']).to be_present
        expect(body['user']['email']).to eq(user.email)
      end
    end

    context '別テナントのIDでログインした場合' do
      it '401 を返す（テナントを跨いだログインはできない）' do
        post '/api/v1/auth/login', params: { email: user.email, password: 'password', tenant_id: tenant_b.id }

        expect(response).to have_http_status(:unauthorized)
        expect(JSON.parse(response.body)['error']).to be_present
      end
    end

    context 'tenant_id を指定しない場合' do
      it '401 を返す' do
        post '/api/v1/auth/login', params: { email: user.email, password: 'password' }

        expect(response).to have_http_status(:unauthorized)
      end
    end

    context 'パスワードが違う場合' do
      it '401 を返す' do
        post '/api/v1/auth/login', params: { email: user.email, password: 'wrongpassword', tenant_id: tenant_a.id }

        expect(response).to have_http_status(:unauthorized)
      end
    end

    context '解約済みの受講生が正しいパスワードでログインした場合' do
      it '403 と解約のメッセージを返し、トークンは返さない' do
        user.update!(cancelled_at: Time.current)

        post '/api/v1/auth/login', params: { email: user.email, password: 'password', tenant_id: tenant_a.id }

        expect(response).to have_http_status(:forbidden)
        body = JSON.parse(response.body)
        expect(body['error']).to eq('このアカウントは解約されています')
        expect(body['token']).to be_nil
      end
    end

    context '解約済みの受講生がパスワードを間違えた場合' do
      it '解約済みかどうかは明かさず 401 を返す' do
        user.update!(cancelled_at: Time.current)

        post '/api/v1/auth/login', params: { email: user.email, password: 'wrongpassword', tenant_id: tenant_a.id }

        expect(response).to have_http_status(:unauthorized)
      end
    end
  end

  describe 'POST /api/v1/auth/google/login' do
    let!(:user) { create(:user, email: 'taro@example.com', tenant: tenant_a) }

    before(:each) do
      allow(GoogleIdTokenVerifier).to receive(:verify!).with('valid-credential').and_return('taro@example.com')
    end

    context '登録済みの受講生が自分のスクールでログインした場合' do
      it 'トークンとユーザー情報を返す' do
        post '/api/v1/auth/google/login', params: { credential: 'valid-credential', tenant_id: tenant_a.id }

        expect(response).to have_http_status(:ok)
        body = JSON.parse(response.body)
        expect(JwtHelper.decode(body['token'])).to include('id' => user.id, 'role' => 'user')
        expect(body['user']['email']).to eq(user.email)
      end
    end

    context '別のスクールの tenant_id でログインした場合' do
      it '404 とアカウント登録のメッセージを返す' do
        post '/api/v1/auth/google/login', params: { credential: 'valid-credential', tenant_id: tenant_b.id }

        expect(response).to have_http_status(:not_found)
        expect(JSON.parse(response.body)['error']).to eq('アカウント登録をしてください')
      end
    end

    context 'tenant_id を指定しない場合' do
      it '404 を返す' do
        post '/api/v1/auth/google/login', params: { credential: 'valid-credential' }

        expect(response).to have_http_status(:not_found)
      end
    end

    context 'Google のメールに当たる受講生がいない場合' do
      before(:each) do
        allow(GoogleIdTokenVerifier).to receive(:verify!).and_return('nobody@example.com')
      end

      it '404 を返し、受講生を作らない' do
        expect {
          post '/api/v1/auth/google/login', params: { credential: 'valid-credential', tenant_id: tenant_a.id }
        }.not_to change(User, :count)

        expect(response).to have_http_status(:not_found)
        expect(JSON.parse(response.body)['error']).to eq('アカウント登録をしてください')
      end
    end

    context '解約済みの受講生の場合' do
      it '403 と解約のメッセージを返し、トークンは返さない' do
        user.update!(cancelled_at: Time.current)

        post '/api/v1/auth/google/login', params: { credential: 'valid-credential', tenant_id: tenant_a.id }

        expect(response).to have_http_status(:forbidden)
        body = JSON.parse(response.body)
        expect(body['error']).to eq('このアカウントは解約されています')
        expect(body['token']).to be_nil
      end
    end

    context 'ID トークンの検証に失敗した場合' do
      before(:each) do
        allow(GoogleIdTokenVerifier).to receive(:verify!).and_raise(GoogleIdTokenVerifier::InvalidTokenError)
      end

      it '401 と認証失敗のメッセージを返す' do
        post '/api/v1/auth/google/login', params: { credential: 'broken-credential', tenant_id: tenant_a.id }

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
        post '/api/v1/auth/google/login', params: { credential: 'valid-credential', tenant_id: tenant_a.id }

        expect(response).to have_http_status(:unauthorized)
        expect(JSON.parse(response.body)['error']).to eq('Google のメールアドレスが確認されていません')
      end
    end
  end

  describe 'POST /api/v1/auth/signup' do
    context '有効な tenant_id を指定した場合' do
      it 'ユーザーを作成し、指定した tenant に紐付ける' do
        expect do
          post '/api/v1/auth/signup', params: {
            name: 'テスト太郎',
            email: 'newuser@example.com',
            password: 'password',
            password_confirmation: 'password',
            tenant_id: tenant_a.id
          }
        end.to change(User, :count).by(1)

        expect(response).to have_http_status(:created)
        expect(User.last.tenant_id).to eq(tenant_a.id)
      end
    end

    context 'tenant_id を指定しない場合' do
      it '422 を返し、ユーザーを作成しない' do
        expect do
          post '/api/v1/auth/signup', params: {
            name: 'テスト太郎',
            email: 'newuser2@example.com',
            password: 'password',
            password_confirmation: 'password'
          }
        end.not_to change(User, :count)

        expect(response).to have_http_status(:unprocessable_content)
      end
    end

    context '存在しない tenant_id を指定した場合' do
      it '422 を返し、ユーザーを作成しない' do
        expect do
          post '/api/v1/auth/signup', params: {
            name: 'テスト太郎',
            email: 'newuser3@example.com',
            password: 'password',
            password_confirmation: 'password',
            tenant_id: 999_999
          }
        end.not_to change(User, :count)

        expect(response).to have_http_status(:unprocessable_content)
      end
    end

    context '生年月日を入れて登録した場合' do
      let(:birthday_params) do
        { name: 'テスト花子', email: 'hanako@example.com', password: 'password', password_confirmation: 'password',
          birthday: '1995-05-15', tenant_id: tenant_a.id }
      end

      it 'プロフィールを作り、生年月日を保存する' do
        expect { post '/api/v1/auth/signup', params: birthday_params }.to change(Profile, :count).by(1)

        expect(response).to have_http_status(:created)
        expect(User.find_by(email: 'hanako@example.com').profile.birthday).to eq(Date.new(1995, 5, 15))
      end

      it 'プロフィールを保存できなければ 422 を返し、ユーザーも作成しない' do
        allow_any_instance_of(Profile).to receive(:save!).and_raise(ActiveRecord::RecordInvalid.new(Profile.new))

        expect { post '/api/v1/auth/signup', params: birthday_params }.not_to change(User, :count)

        expect(response).to have_http_status(:unprocessable_content)
      end

      it '生年月日が日付でなければ 422 を返し、ユーザーもプロフィールも作成しない' do
        expect { post '/api/v1/auth/signup', params: birthday_params.merge(birthday: 'abc') }
          .not_to change(User, :count)

        expect(response).to have_http_status(:unprocessable_content)
        expect(Profile.count).to eq(0)
      end
    end
  end

  describe 'GET /api/v1/auth/me' do
    let!(:user_a) { create(:user, tenant: tenant_a) }
    let!(:user_b) { create(:user, tenant: tenant_b) }

    def token_for(user)
      JwtHelper.encode(id: user.id, role: 'user')
    end

    it 'リクエストパラメータではなく、認証済みユーザー自身の tenant_id を返す' do
      get '/api/v1/auth/me', headers: { 'Authorization' => "Bearer #{token_for(user_a)}" }

      expect(response).to have_http_status(:ok)
      expect(JSON.parse(response.body)['user']['tenantId']).to eq(tenant_a.id.to_s)
    end

    it 'ユーザーが異なればテナントの判定結果も異なる' do
      get '/api/v1/auth/me', headers: { 'Authorization' => "Bearer #{token_for(user_b)}" }

      expect(JSON.parse(response.body)['user']['tenantId']).to eq(tenant_b.id.to_s)
    end

    it '解約前に取ったトークンでも、解約後は 401 になる' do
      token = token_for(user_a)
      user_a.update!(cancelled_at: Time.current)

      get '/api/v1/auth/me', headers: { 'Authorization' => "Bearer #{token}" }

      expect(response).to have_http_status(:unauthorized)
    end
  end
end
