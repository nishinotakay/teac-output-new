class GoogleIdTokenVerifier
  class InvalidTokenError < StandardError; end
  class UnverifiedEmailError < StandardError; end

  def self.verify!(credential)
    client_id = ENV.fetch('GOOGLE_CLIENT_ID', '')
    raise InvalidTokenError, 'GOOGLE_CLIENT_ID が設定されていません' if client_id.blank?
    raise InvalidTokenError, 'credential がありません' if credential.blank?

    payload = Google::Auth::IDTokens.verify_oidc(credential, aud: client_id)
    raise UnverifiedEmailError unless payload['email_verified'] == true

    payload['email'].downcase
  rescue Google::Auth::IDTokens::VerificationError, Google::Auth::IDTokens::KeySourceError => e
    raise InvalidTokenError, e.message
  end
end
