class Api::V1::Auth::ManagersController < Api::V1::BaseController
  include TwoFactorLogin

  skip_before_action :authenticate!, only: %i[login verify_two_factor resend_two_factor]

  # POST /api/v1/manager/auth/login
  def login
    manager = Manager.find_by(email: params[:email]&.downcase)
    return render json: { error: 'メールアドレスまたはパスワードが違います' }, status: :unauthorized unless manager&.valid_password?(params[:password])

    two_factor_enabled? ? start_two_factor(manager) : render_login_success(manager)
  end

  # POST /api/v1/manager/auth/two_factor/verify
  def verify_two_factor
    verify_two_factor_for('Manager')
  end

  # POST /api/v1/manager/auth/two_factor/resend
  def resend_two_factor
    resend_two_factor_for('Manager')
  end

  # DELETE /api/v1/manager/auth/logout
  def logout
    render json: { message: 'ログアウトしました' }
  end

  # GET /api/v1/manager/auth/me
  def me
    render json: { manager: manager_json(@current_manager) }
  end

  private

  def render_login_success(manager)
    render json: { token: JwtHelper.encode(id: manager.id, role: 'manager'), manager: manager_json(manager) }
  end
end
