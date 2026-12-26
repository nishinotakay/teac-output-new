class LoginPasscode < ApplicationRecord
  EXPIRES_IN = 10.minutes
  RESEND_INTERVAL = 60.seconds
  MAX_FAILED_ATTEMPTS = 5
  HOURLY_SEND_LIMIT = 10

  belongs_to :authenticatable, polymorphic: true

  before_validation :assign_new_challenge_token, :assign_new_passcode, on: :create

  attr_reader :raw_challenge_token, :raw_passcode

  def self.send_limit_reached?(authenticatable)
    where(authenticatable: authenticatable).where(last_sent_at: 1.hour.ago..).sum(:sent_count) >= HOURLY_SEND_LIMIT
  end

  def self.issue!(authenticatable)
    transaction do
      where(authenticatable: authenticatable, used_at: nil).where(expires_at: Time.current..).update_all(expires_at: Time.current)
      create!(authenticatable: authenticatable)
    end
  end

  def self.find_by_challenge_token(raw_challenge_token, authenticatable_type)
    return nil if raw_challenge_token.blank?

    find_by(challenge_token_digest: digest_challenge_token(raw_challenge_token.to_s), authenticatable_type: authenticatable_type)
  end

  def self.digest_challenge_token(raw_challenge_token)
    OpenSSL::Digest::SHA256.hexdigest(raw_challenge_token)
  end

  def self.digest_passcode(raw_passcode)
    OpenSSL::HMAC.hexdigest('SHA256', Rails.application.secret_key_base, raw_passcode)
  end

  def usable?
    used_at.nil? && expires_at.future? && failed_attempts < MAX_FAILED_ATTEMPTS
  end

  def verify!(raw_passcode)
    with_lock do
      if usable? && passcode_matches?(raw_passcode)
        update!(used_at: Time.current)
        :verified
      elsif usable?
        increment!(:failed_attempts)
        usable? ? :wrong_passcode : :expired
      else
        :expired
      end
    end
  end

  def remaining_attempts
    MAX_FAILED_ATTEMPTS - failed_attempts
  end

  def resend_available_at
    last_sent_at + RESEND_INTERVAL
  end

  def resend_available?
    resend_available_at.past?
  end

  def resend!
    assign_new_passcode
    self.failed_attempts = 0
    save!
  end

  private

  def assign_new_challenge_token
    @raw_challenge_token = SecureRandom.urlsafe_base64(32)
    self.challenge_token_digest = self.class.digest_challenge_token(@raw_challenge_token)
  end

  def assign_new_passcode
    @raw_passcode = SecureRandom.random_number(1_000_000).to_s.rjust(6, '0')
    self.passcode_digest = self.class.digest_passcode(@raw_passcode)
    self.expires_at = EXPIRES_IN.from_now
    self.last_sent_at = Time.current
    self.sent_count += 1
  end

  def passcode_matches?(raw_passcode)
    ActiveSupport::SecurityUtils.secure_compare(passcode_digest, self.class.digest_passcode(raw_passcode.to_s))
  end
end
