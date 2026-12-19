class Api::V1::Auth::UsersController < Api::V1::BaseController
  skip_before_action :authenticate!, only: %i[signup login google_login]

  # POST /api/v1/auth/signup
  def signup
    user = User.new(signup_params)
    user.proaka ||= Proaka.order(:id).first
    # Devise の confirmable をスキップして即有効化
    user.skip_confirmation!

    if save_user_with_profile(user)
      token = JwtHelper.encode(id: user.id, role: 'user')
      render json: { token: token, user: user_json(user) }, status: :created
    else
      render json: { errors: user.errors.full_messages }, status: :unprocessable_content
    end
  end

  # POST /api/v1/auth/login
  def login
    user = User.find_by(email: params[:email]&.downcase, tenant_id: params[:tenant_id])
    if user&.valid_password?(params[:password])
      return render json: { error: 'このアカウントは解約されています' }, status: :forbidden if user.cancelled?

      token = JwtHelper.encode(id: user.id, role: 'user')
      render json: { token: token, user: user_json(user) }
    else
      render json: { error: 'メールアドレスまたはパスワードが違います' }, status: :unauthorized
    end
  end

  # POST /api/v1/auth/google/login
  def google_login
    email = GoogleIdTokenVerifier.verify!(params[:credential])
    user = User.find_by(email: email, tenant_id: params[:tenant_id])
    return render json: { error: 'アカウント登録をしてください' }, status: :not_found unless user
    return render json: { error: 'このアカウントは解約されています' }, status: :forbidden if user.cancelled?

    token = JwtHelper.encode(id: user.id, role: 'user')
    render json: { token: token, user: user_json(user) }
  rescue GoogleIdTokenVerifier::InvalidTokenError => e
    Rails.logger.warn("[google_login] #{e.message}")
    render json: { error: 'Google での認証に失敗しました' }, status: :unauthorized
  rescue GoogleIdTokenVerifier::UnverifiedEmailError => e
    Rails.logger.warn("[google_login] #{e.message}")
    render json: { error: 'Google のメールアドレスが確認されていません' }, status: :unauthorized
  end

  # DELETE /api/v1/auth/logout
  def logout
    render json: { message: 'ログアウトしました' }
  end

  # GET /api/v1/auth/me
  def me
    render json: { user: user_json(@current_user) }
  end

  private

  def save_user_with_profile(user)
    User.transaction do
      user.save!
      if params[:birthday].present?
        profile = Profile.new(user: user, birthday: params[:birthday], registration_date: Date.today, hobby: '')
        profile.save!(context: :signup)
      end
      true
    end
  rescue ActiveRecord::RecordInvalid => e
    user.errors.merge!(e.record.errors) unless e.record.equal?(user)
    false
  end

  def signup_params
    params.permit(:name, :email, :password, :password_confirmation, :gender, :tenant_id)
  end
end
