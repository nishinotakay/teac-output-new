module TwoFactorLogin
  private

  def two_factor_enabled?
    ENV['TWO_FACTOR_ENABLED'] == 'true'
  end

  def start_two_factor(authenticatable)
    return render_send_limit_reached if LoginPasscode.send_limit_reached?(authenticatable)

    login_passcode = LoginPasscode.issue!(authenticatable)
    deliver_passcode_and_render(login_passcode, login_passcode.raw_challenge_token)
  end

  def verify_two_factor_for(authenticatable_type)
    return head :not_found unless two_factor_enabled?

    login_passcode = LoginPasscode.find_by_challenge_token(params[:challenge_token], authenticatable_type)
    return render_two_factor_expired unless login_passcode

    case login_passcode.verify!(params[:passcode])
    when :verified
      render_login_success(login_passcode.authenticatable)
    when :wrong_passcode
      render json: { error: 'パスコードが違います', remainingAttempts: login_passcode.remaining_attempts }, status: :unauthorized
    else
      render_two_factor_expired
    end
  end

  def resend_two_factor_for(authenticatable_type)
    return head :not_found unless two_factor_enabled?

    login_passcode = LoginPasscode.find_by_challenge_token(params[:challenge_token], authenticatable_type)
    return render_two_factor_expired unless login_passcode&.usable?
    return render json: { error: 'パスコードの再送は 60 秒後にできます' }, status: :too_many_requests unless login_passcode.resend_available?
    return render_send_limit_reached if LoginPasscode.send_limit_reached?(login_passcode.authenticatable)

    login_passcode.resend!
    deliver_passcode_and_render(login_passcode, params[:challenge_token])
  end

  def deliver_passcode_and_render(login_passcode, raw_challenge_token)
    recipient_email = login_passcode.authenticatable.email
    LoginPasscodeMailer.passcode(recipient_email: recipient_email, raw_passcode: login_passcode.raw_passcode).deliver_now
    render json: two_factor_challenge_json(login_passcode, raw_challenge_token)
  rescue StandardError => e
    Rails.logger.error("[two_factor] #{e.class}: #{e.message}")
    render json: { error: 'パスコードのメールを送れませんでした。時間をおいてもう一度お試しください' }, status: :service_unavailable
  end

  def two_factor_challenge_json(login_passcode, raw_challenge_token)
    {
      twoFactorRequired: true,
      challengeToken:    raw_challenge_token,
      maskedEmail:       mask_email(login_passcode.authenticatable.email),
      expiresAt:         login_passcode.expires_at.iso8601,
      resendAvailableAt: login_passcode.resend_available_at.iso8601
    }
  end

  def mask_email(email)
    local_part, domain = email.split('@', 2)
    "#{local_part[0]}****@#{domain}"
  end

  def render_two_factor_expired
    render json: { error: 'パスコードの有効期限が切れました。もう一度ログインしてください' }, status: :unauthorized
  end

  def render_send_limit_reached
    render json: { error: 'しばらくしてからログインしてください' }, status: :too_many_requests
  end
end
