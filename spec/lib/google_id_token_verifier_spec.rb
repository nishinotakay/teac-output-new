require 'rails_helper'

RSpec.describe GoogleIdTokenVerifier do
  describe '.verify!' do
    let(:client_id) { 'test-client-id.apps.googleusercontent.com' }
    let(:payload) { { 'email' => 'Test_User0@Gmail.com', 'email_verified' => true } }

    before(:each) do
      allow(ENV).to receive(:fetch).and_call_original
      allow(ENV).to receive(:fetch).with('GOOGLE_CLIENT_ID', '').and_return(client_id)
      allow(Google::Auth::IDTokens).to receive(:verify_oidc)
        .with('valid-credential', aud: client_id).and_return(payload)
    end

    context '検証に成功し、メールが確認済みのとき' do
      it 'aud にクライアント ID を渡し、小文字にそろえたメールを返す' do
        expect(described_class.verify!('valid-credential')).to eq 'test_user0@gmail.com'
      end
    end

    context 'email_verified が false のとき' do
      let(:payload) { { 'email' => 'test_user0@gmail.com', 'email_verified' => false } }

      it 'UnverifiedEmailError を出す' do
        expect { described_class.verify!('valid-credential') }
          .to raise_error(GoogleIdTokenVerifier::UnverifiedEmailError)
      end
    end

    context 'email_verified が無いとき' do
      let(:payload) { { 'email' => 'test_user0@gmail.com' } }

      it 'UnverifiedEmailError を出す' do
        expect { described_class.verify!('valid-credential') }
          .to raise_error(GoogleIdTokenVerifier::UnverifiedEmailError)
      end
    end

    context 'aud が一致しないとき' do
      before(:each) do
        allow(Google::Auth::IDTokens).to receive(:verify_oidc)
          .and_raise(Google::Auth::IDTokens::AudienceMismatchError, 'Token aud mismatch')
      end

      it 'InvalidTokenError を出す' do
        expect { described_class.verify!('valid-credential') }
          .to raise_error(GoogleIdTokenVerifier::InvalidTokenError)
      end
    end

    context '期限が切れているとき' do
      before(:each) do
        allow(Google::Auth::IDTokens).to receive(:verify_oidc)
          .and_raise(Google::Auth::IDTokens::ExpiredTokenError, 'Token signature is expired')
      end

      it 'InvalidTokenError を出す' do
        expect { described_class.verify!('valid-credential') }
          .to raise_error(GoogleIdTokenVerifier::InvalidTokenError)
      end
    end

    context 'Google の公開鍵を取得できないとき' do
      before(:each) do
        allow(Google::Auth::IDTokens).to receive(:verify_oidc)
          .and_raise(Google::Auth::IDTokens::KeySourceError, 'Unable to retrieve data')
      end

      it 'InvalidTokenError を出す' do
        expect { described_class.verify!('valid-credential') }
          .to raise_error(GoogleIdTokenVerifier::InvalidTokenError)
      end
    end

    context 'credential が空のとき' do
      it 'Google に問い合わせずに InvalidTokenError を出す' do
        expect(Google::Auth::IDTokens).not_to receive(:verify_oidc)
        expect { described_class.verify!('') }
          .to raise_error(GoogleIdTokenVerifier::InvalidTokenError)
      end
    end

    context 'GOOGLE_CLIENT_ID が設定されていないとき' do
      let(:client_id) { '' }

      it 'Google に問い合わせずに InvalidTokenError を出す' do
        expect(Google::Auth::IDTokens).not_to receive(:verify_oidc)
        expect { described_class.verify!('valid-credential') }
          .to raise_error(GoogleIdTokenVerifier::InvalidTokenError)
      end
    end
  end
end
