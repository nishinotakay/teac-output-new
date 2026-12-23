class Api::V1::Auth::AdminsController < Api::V1::BaseController
  include TwoFactorLogin

  skip_before_action :authenticate!, only: %i[login google_login verify_two_factor resend_two_factor]

  # POST /api/v1/admin/auth/login
  def login
    admin = Admin.find_by(email: params[:email]&.downcase)
    return render json: { error: 'メールアドレスまたはパスワードが違います' }, status: :unauthorized unless admin&.valid_password?(params[:password])

    two_factor_enabled? ? start_two_factor(admin) : render_login_success(admin)
  end

  # POST /api/v1/admin/auth/two_factor/verify
  def verify_two_factor
    verify_two_factor_for('Admin')
  end

  # POST /api/v1/admin/auth/two_factor/resend
  def resend_two_factor
    resend_two_factor_for('Admin')
  end

  # POST /api/v1/admin/auth/google/login
  def google_login
    email = GoogleIdTokenVerifier.verify!(params[:credential])
    admin = Admin.find_by(email: email)
    return render json: { error: 'アカウント登録をしてください' }, status: :not_found unless admin

    token = JwtHelper.encode(id: admin.id, role: 'admin')
    render json: { token: token, admin: admin_json(admin) }
  rescue GoogleIdTokenVerifier::InvalidTokenError => e
    Rails.logger.warn("[google_login] #{e.message}")
    render json: { error: 'Google での認証に失敗しました' }, status: :unauthorized
  rescue GoogleIdTokenVerifier::UnverifiedEmailError => e
    Rails.logger.warn("[google_login] #{e.message}")
    render json: { error: 'Google のメールアドレスが確認されていません' }, status: :unauthorized
  end

  # DELETE /api/v1/admin/auth/logout
  def logout
    render json: { message: 'ログアウトしました' }
  end

  # GET /api/v1/admin/auth/me
  def me
    render json: { admin: admin_json(@current_admin) }
  end

  private

  def render_login_success(admin)
    render json: { token: JwtHelper.encode(id: admin.id, role: 'admin'), admin: admin_json(admin) }
  end
end
