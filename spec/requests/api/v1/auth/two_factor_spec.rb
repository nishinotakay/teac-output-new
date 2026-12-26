# frozen_string_literal: true

require 'rails_helper'

RSpec.shared_examples '2段階認証つきのログイン' do |base_path:, account_key:|
  let(:auth_path) { base_path }

  context 'TWO_FACTOR_ENABLED が true のとき' do
    before(:each) { enable_two_factor }

    describe 'POST login' do
      it 'JWT を返さず、合言葉を返してパスコードのメールを 1 通送る' do
        post "#{auth_path}/login", params: login_params

        expect(response).to have_http_status(:ok)
        expect(json['token']).to be_nil
        expect(json['twoFactorRequired']).to be(true)
        expect(json['challengeToken']).to be_present
        expect(json['maskedEmail']).to eq("#{account.email[0]}****@#{account.email.split('@').last}")
        expect(json['expiresAt']).to be_present
        expect(json['resendAvailableAt']).to be_present

        expect(passcode_mails.size).to eq(1)
        mail = passcode_mails.last
        expect(mail.to).to eq([account.email])
        expect(mail.from).to eq(['tech_video@gmail.com'])
        expect(mail.subject).to eq('【テックプット】ログイン用パスコード')
      end

      it '合言葉とパスコードを生のまま保存しない' do
        challenge_token = login_and_fetch_challenge_token
        login_passcode = LoginPasscode.last

        expect(login_passcode.authenticatable).to eq(account)
        expect(login_passcode.challenge_token_digest).not_to eq(challenge_token)
        expect(login_passcode.passcode_digest).not_to eq(last_mailed_passcode)
      end

      it 'パスワードが違うと 401 で、メールを送らない' do
        post "#{auth_path}/login", params: login_params.merge(password: 'wrong-password')

        expect(response).to have_http_status(:unauthorized)
        expect(passcode_mails).to be_empty
        expect(LoginPasscode.count).to eq(0)
      end

      it 'ログインし直すと、前の合言葉は使えなくなる' do
        old_challenge_token = login_and_fetch_challenge_token
        old_passcode = last_mailed_passcode
        login_and_fetch_challenge_token

        post "#{auth_path}/two_factor/verify", params: { challenge_token: old_challenge_token, passcode: old_passcode }

        expect(response).to have_http_status(:unauthorized)
        expect(json['error']).to eq(expired_message)
      end

      it '1 時間に 10 通送った後の 11 通目は 429 で、メールを送らない' do
        LoginPasscode.issue!(account).update_columns(sent_count: 10)

        post "#{auth_path}/login", params: login_params

        expect(response).to have_http_status(:too_many_requests)
        expect(json['error']).to eq('しばらくしてからログインしてください')
        expect(passcode_mails).to be_empty
      end

      it '1 時間より前に送った分は数えない' do
        LoginPasscode.issue!(account).update_columns(sent_count: 10, last_sent_at: 61.minutes.ago)

        post "#{auth_path}/login", params: login_params

        expect(response).to have_http_status(:ok)
      end

      it 'メールを送れないと 503 を返し、JWT は返さない' do
        allow_any_instance_of(ActionMailer::MessageDelivery).to receive(:deliver_now).and_raise(Errno::ECONNREFUSED)

        post "#{auth_path}/login", params: login_params

        expect(response).to have_http_status(:service_unavailable)
        expect(json['error']).to eq('パスコードのメールを送れませんでした。時間をおいてもう一度お試しください')
        expect(json['token']).to be_nil
      end
    end

    describe 'POST two_factor/verify' do
      let!(:challenge_token) { login_and_fetch_challenge_token }
      let!(:passcode) { last_mailed_passcode }

      it '正しいパスコードで、今のログイン成功と同じ形の JWT を返し、その JWT でログイン後の API を使える' do
        post "#{auth_path}/two_factor/verify", params: { challenge_token: challenge_token, passcode: passcode }

        expect(response).to have_http_status(:ok)
        expect(json['token']).to be_present
        expect(json[account_key]['id']).to eq(account.id.to_s)
        expect(LoginPasscode.last.used_at).to be_present

        get "#{auth_path}/me", headers: { 'Authorization' => "Bearer #{json['token']}" }
        expect(response).to have_http_status(:ok)
      end

      it '間違えると 401 と残り回数を返す' do
        post "#{auth_path}/two_factor/verify", params: { challenge_token: challenge_token, passcode: wrong_passcode_for(passcode) }

        expect(response).to have_http_status(:unauthorized)
        expect(json['error']).to eq('パスコードが違います')
        expect(json['remainingAttempts']).to eq(4)
        expect(json['token']).to be_nil
      end

      it '5 回間違えた後は、正しいパスコードでも 401' do
        5.times do
          post "#{auth_path}/two_factor/verify", params: { challenge_token: challenge_token, passcode: wrong_passcode_for(passcode) }
        end
        expect(json['error']).to eq(expired_message)

        post "#{auth_path}/two_factor/verify", params: { challenge_token: challenge_token, passcode: passcode }

        expect(response).to have_http_status(:unauthorized)
        expect(json['error']).to eq(expired_message)
        expect(json['token']).to be_nil
      end

      it '期限が切れていると、正しいパスコードでも 401' do
        LoginPasscode.last.update_columns(expires_at: 1.second.ago)

        post "#{auth_path}/two_factor/verify", params: { challenge_token: challenge_token, passcode: passcode }

        expect(response).to have_http_status(:unauthorized)
        expect(json['error']).to eq(expired_message)
      end

      it '一度使ったパスコードは、2 回目は 401' do
        post "#{auth_path}/two_factor/verify", params: { challenge_token: challenge_token, passcode: passcode }
        post "#{auth_path}/two_factor/verify", params: { challenge_token: challenge_token, passcode: passcode }

        expect(response).to have_http_status(:unauthorized)
        expect(json['error']).to eq(expired_message)
      end

      it '別のロールの合言葉では、パスコードが合っていても 401' do
        other_role_login_passcode = LoginPasscode.issue!(other_role_account)

        post "#{auth_path}/two_factor/verify",
          params: { challenge_token: other_role_login_passcode.raw_challenge_token, passcode: other_role_login_passcode.raw_passcode }

        expect(response).to have_http_status(:unauthorized)
        expect(json['error']).to eq(expired_message)
        expect(other_role_login_passcode.reload.used_at).to be_nil
      end

      it '合言葉が空なら 401' do
        post "#{auth_path}/two_factor/verify", params: { challenge_token: '', passcode: passcode }

        expect(response).to have_http_status(:unauthorized)
        expect(json['error']).to eq(expired_message)
      end
    end

    describe 'POST two_factor/resend' do
      let!(:challenge_token) { login_and_fetch_challenge_token }
      let!(:passcode) { last_mailed_passcode }

      it '送ってから 60 秒以内は 429 で、メールを送らない' do
        post "#{auth_path}/two_factor/resend", params: { challenge_token: challenge_token }

        expect(response).to have_http_status(:too_many_requests)
        expect(json['error']).to eq('パスコードの再送は 60 秒後にできます')
        expect(passcode_mails.size).to eq(1)
      end

      it '60 秒たつと、同じ合言葉で新しいパスコードを送り、古いパスコードは使えなくなる' do
        LoginPasscode.last.update_columns(last_sent_at: 61.seconds.ago)
        allow(SecureRandom).to receive(:random_number).with(1_000_000).and_return(passcode == '222222' ? 333_333 : 222_222)

        post "#{auth_path}/two_factor/resend", params: { challenge_token: challenge_token }

        expect(response).to have_http_status(:ok)
        expect(json['challengeToken']).to eq(challenge_token)
        expect(passcode_mails.size).to eq(2)
        new_passcode = last_mailed_passcode

        post "#{auth_path}/two_factor/verify", params: { challenge_token: challenge_token, passcode: passcode }
        expect(response).to have_http_status(:unauthorized)
        expect(json['error']).to eq('パスコードが違います')

        post "#{auth_path}/two_factor/verify", params: { challenge_token: challenge_token, passcode: new_passcode }
        expect(response).to have_http_status(:ok)
        expect(json['token']).to be_present
      end

      it '再送すると、間違えた回数が 0 に戻る' do
        4.times do
          post "#{auth_path}/two_factor/verify", params: { challenge_token: challenge_token, passcode: wrong_passcode_for(passcode) }
        end
        LoginPasscode.last.update_columns(last_sent_at: 61.seconds.ago)
        post "#{auth_path}/two_factor/resend", params: { challenge_token: challenge_token }

        post "#{auth_path}/two_factor/verify", params: { challenge_token: challenge_token, passcode: wrong_passcode_for(last_mailed_passcode) }

        expect(json['remainingAttempts']).to eq(4)
      end

      it '1 時間の上限に達していると 429 で、メールを送らない' do
        LoginPasscode.last.update_columns(sent_count: 10, last_sent_at: 61.seconds.ago)

        post "#{auth_path}/two_factor/resend", params: { challenge_token: challenge_token }

        expect(response).to have_http_status(:too_many_requests)
        expect(json['error']).to eq('しばらくしてからログインしてください')
        expect(passcode_mails.size).to eq(1)
      end

      it '合言葉が無効なら 401' do
        post "#{auth_path}/two_factor/resend", params: { challenge_token: 'invalid-token' }

        expect(response).to have_http_status(:unauthorized)
        expect(json['error']).to eq(expired_message)
      end
    end
  end

  context 'TWO_FACTOR_ENABLED が無いとき' do
    before(:each) { stub_two_factor_enabled(nil) }

    it '今と同じく、すぐ JWT を返し、メールは送らない' do
      post "#{auth_path}/login", params: login_params

      expect(response).to have_http_status(:ok)
      expect(json['token']).to be_present
      expect(json[account_key]['id']).to eq(account.id.to_s)
      expect(passcode_mails).to be_empty
      expect(LoginPasscode.count).to eq(0)
    end

    it 'verify と resend は 404' do
      login_passcode = LoginPasscode.issue!(account)

      post "#{auth_path}/two_factor/verify", params: { challenge_token: login_passcode.raw_challenge_token, passcode: login_passcode.raw_passcode }
      expect(response).to have_http_status(:not_found)

      post "#{auth_path}/two_factor/resend", params: { challenge_token: login_passcode.raw_challenge_token }
      expect(response).to have_http_status(:not_found)
    end
  end
end

RSpec.describe '2段階認証（メールのパスコード）' do
  let(:tenant) { create(:tenant) }
  let(:expired_message) { 'パスコードの有効期限が切れました。もう一度ログインしてください' }

  def json
    JSON.parse(response.body)
  end

  def enable_two_factor
    stub_two_factor_enabled('true')
  end

  def stub_two_factor_enabled(value)
    allow(ENV).to receive(:[]).and_call_original
    allow(ENV).to receive(:[]).with('TWO_FACTOR_ENABLED').and_return(value)
    account
    ActionMailer::Base.deliveries.clear
  end

  def passcode_mails
    ActionMailer::Base.deliveries.select { |mail| mail.subject == '【テックプット】ログイン用パスコード' }
  end

  def login_and_fetch_challenge_token
    post "#{auth_path}/login", params: login_params
    json['challengeToken']
  end

  def last_mailed_passcode
    passcode_mails.last.text_part.decoded[/\d{6}/]
  end

  def wrong_passcode_for(passcode)
    passcode == '000000' ? '111111' : '000000'
  end

  describe '受講生' do
    let(:account) { create(:user, password: 'password', tenant: tenant) }
    let(:login_params) { { email: account.email, password: 'password', tenant_id: tenant.id } }
    let(:other_role_account) { create(:admin, tenant: tenant) }

    it_behaves_like '2段階認証つきのログイン', base_path: '/api/v1/auth', account_key: 'user'

    context '解約済みの受講生（TWO_FACTOR_ENABLED が true）' do
      let(:auth_path) { '/api/v1/auth' }

      before(:each) { enable_two_factor }

      it 'ログインは 403 で、パスコードのメールを送らない' do
        account.update!(cancelled_at: Time.current)

        post "#{auth_path}/login", params: login_params

        expect(response).to have_http_status(:forbidden)
        expect(json['error']).to eq('このアカウントは解約されています')
        expect(passcode_mails).to be_empty
      end

      it 'パスコードを送った後に解約されたら、正しいパスコードでも 403 で JWT を返さない' do
        challenge_token = login_and_fetch_challenge_token
        passcode = last_mailed_passcode
        account.update!(cancelled_at: Time.current)

        post "#{auth_path}/two_factor/verify", params: { challenge_token: challenge_token, passcode: passcode }

        expect(response).to have_http_status(:forbidden)
        expect(json['error']).to eq('このアカウントは解約されています')
        expect(json['token']).to be_nil
      end
    end
  end

  describe '講師' do
    let(:account) { create(:admin, password: 'password', password_confirmation: 'password', tenant: tenant) }
    let(:login_params) { { email: account.email, password: 'password' } }
    let(:other_role_account) { create(:user, tenant: tenant) }

    it_behaves_like '2段階認証つきのログイン', base_path: '/api/v1/admin/auth', account_key: 'admin'
  end

  describe 'マネージャー' do
    let(:account) { create(:manager, password: 'password') }
    let(:login_params) { { email: account.email, password: 'password' } }
    let(:other_role_account) { create(:admin, tenant: tenant) }

    it_behaves_like '2段階認証つきのログイン', base_path: '/api/v1/manager/auth', account_key: 'manager'
  end
end
