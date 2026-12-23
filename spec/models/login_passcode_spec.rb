# frozen_string_literal: true

require 'rails_helper'

RSpec.describe LoginPasscode do
  include ActiveSupport::Testing::TimeHelpers

  let(:user) { create(:user) }

  def wrong_passcode_for(passcode)
    passcode == '000000' ? '111111' : '000000'
  end

  describe '.issue!' do
    it '合言葉とパスコードはハッシュだけを保存し、生の値は発行した直後だけ取り出せる' do
      login_passcode = described_class.issue!(user)

      expect(login_passcode.raw_challenge_token).to be_present
      expect(login_passcode.raw_passcode).to match(/\A\d{6}\z/)
      expect(login_passcode.challenge_token_digest).not_to eq(login_passcode.raw_challenge_token)
      expect(login_passcode.passcode_digest).not_to eq(login_passcode.raw_passcode)

      reloaded = described_class.find(login_passcode.id)
      expect(reloaded.raw_challenge_token).to be_nil
      expect(reloaded.raw_passcode).to be_nil
    end

    it '期限は 10 分後、送った通数は 1、間違えた回数は 0 で作る' do
      issued_at = Time.zone.local(2026, 12, 23, 10, 0, 0)
      login_passcode = nil
      travel_to(issued_at) { login_passcode = described_class.issue!(user) }

      expect(login_passcode.expires_at).to eq(issued_at + 10.minutes)
      expect(login_passcode.last_sent_at).to eq(issued_at)
      expect(login_passcode.sent_count).to eq(1)
      expect(login_passcode.failed_attempts).to eq(0)
    end

    it '同じ人のまだ使っていない古い合言葉を使えなくし、別の人の合言葉には触らない' do
      old_login_passcode = described_class.issue!(user)
      other_user_login_passcode = described_class.issue!(create(:user))

      new_login_passcode = described_class.issue!(user)

      expect(old_login_passcode.reload).not_to be_usable
      expect(new_login_passcode).to be_usable
      expect(other_user_login_passcode.reload).to be_usable
    end
  end

  describe '.find_by_challenge_token' do
    let!(:login_passcode) { described_class.issue!(user) }

    it '同じロールなら見つかる' do
      expect(described_class.find_by_challenge_token(login_passcode.raw_challenge_token, 'User')).to eq(login_passcode)
    end

    it '別のロールでは見つからない' do
      expect(described_class.find_by_challenge_token(login_passcode.raw_challenge_token, 'Admin')).to be_nil
    end

    it '空なら nil を返す' do
      expect(described_class.find_by_challenge_token('', 'User')).to be_nil
      expect(described_class.find_by_challenge_token(nil, 'User')).to be_nil
    end
  end

  describe '#verify!' do
    let!(:login_passcode) { described_class.issue!(user) }
    let(:raw_passcode) { login_passcode.raw_passcode }

    it '正しいパスコードなら :verified を返し、使った日時を入れる' do
      expect(login_passcode.verify!(raw_passcode)).to eq(:verified)
      expect(login_passcode.reload.used_at).to be_present
    end

    it '一度使ったパスコードは 2 回目は :expired' do
      login_passcode.verify!(raw_passcode)

      expect(login_passcode.verify!(raw_passcode)).to eq(:expired)
    end

    it '間違えると :wrong_passcode を返し、間違えた回数を 1 増やす' do
      expect(login_passcode.verify!(wrong_passcode_for(raw_passcode))).to eq(:wrong_passcode)
      expect(login_passcode.reload.failed_attempts).to eq(1)
      expect(login_passcode.remaining_attempts).to eq(4)
    end

    it '5 回目の間違いで :expired になり、その後は正しいパスコードでも :expired' do
      results = Array.new(5) { login_passcode.verify!(wrong_passcode_for(raw_passcode)) }

      expect(results).to eq(%i[wrong_passcode wrong_passcode wrong_passcode wrong_passcode expired])
      expect(login_passcode.verify!(raw_passcode)).to eq(:expired)
      expect(login_passcode.reload.used_at).to be_nil
    end

    it '期限が切れていれば正しいパスコードでも :expired で、間違えた回数も増やさない' do
      login_passcode.update_columns(expires_at: 1.second.ago)

      expect(login_passcode.verify!(raw_passcode)).to eq(:expired)
      expect(login_passcode.reload.failed_attempts).to eq(0)
    end
  end

  describe '#resend!' do
    let!(:login_passcode) { described_class.issue!(user) }

    it '新しいパスコードに差し替え、期限を延ばし、間違えた回数を 0 に戻し、送った通数を 1 増やす' do
      old_raw_passcode = login_passcode.raw_passcode
      login_passcode.update_columns(failed_attempts: 3, expires_at: 1.minute.from_now, last_sent_at: 61.seconds.ago)
      allow(SecureRandom).to receive(:random_number).with(1_000_000).and_return(old_raw_passcode == '222222' ? 333_333 : 222_222)

      login_passcode.resend!
      login_passcode.reload

      expect(login_passcode.failed_attempts).to eq(0)
      expect(login_passcode.sent_count).to eq(2)
      expect(login_passcode.expires_at).to be > 9.minutes.from_now
      expect(login_passcode.verify!(old_raw_passcode)).to eq(:wrong_passcode)
    end
  end

  describe '#resend_available?' do
    let!(:login_passcode) { described_class.issue!(user) }

    it '送ってから 60 秒以内は false' do
      expect(login_passcode).not_to be_resend_available
    end

    it '60 秒たつと true' do
      login_passcode.update_columns(last_sent_at: 61.seconds.ago)

      expect(login_passcode).to be_resend_available
    end
  end

  describe '.send_limit_reached?' do
    it '1 時間以内に送った通数の合計が 9 なら false、10 なら true' do
      described_class.issue!(user).update_columns(sent_count: 9)
      expect(described_class.send_limit_reached?(user)).to be(false)

      described_class.issue!(user)
      expect(described_class.send_limit_reached?(user)).to be(true)
    end

    it '1 時間より前に送った分は数えない' do
      described_class.issue!(user).update_columns(sent_count: 10, last_sent_at: 61.minutes.ago)

      expect(described_class.send_limit_reached?(user)).to be(false)
    end

    it '別の人の通数は数えない' do
      described_class.issue!(create(:user)).update_columns(sent_count: 10)

      expect(described_class.send_limit_reached?(user)).to be(false)
    end
  end
end
