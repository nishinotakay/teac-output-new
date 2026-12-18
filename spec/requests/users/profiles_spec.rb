require 'rails_helper'

RSpec.describe 'Users::Profiles' do
  let(:user) { create(:user) }

  before(:each) do
    user.confirm
    sign_in user
  end

  describe 'GET /users/profiles/new' do
    it 'プロフィール未登録なら、新規作成画面が開くこと' do
      get new_users_profile_path
      expect(response).to have_http_status(:ok)
    end

    it 'プロフィール登録済みなら、編集画面に移り、登録済みのプロフィールが消えないこと' do
      profile = create(:profile, user: user)
      get new_users_profile_path
      expect(response).to redirect_to(edit_users_profile_path(profile))
      expect(Profile.exists?(profile.id)).to be(true)
    end
  end

  describe 'POST /users/profiles' do
    it 'プロフィール登録済みなら、編集画面に移り、登録済みのプロフィールが書き換わらないこと' do
      profile = create(:profile, user: user, hobby: '読書')
      post users_profiles_path, params: { profile: { registration_date: '2026-12-12', hobby: '上書き', user_attributes: { id: user.id, name: user.name } } }
      expect(response).to redirect_to(edit_users_profile_path(profile))
      expect(profile.reload.hobby).to eq('読書')
      expect(Profile.where(user_id: user.id).count).to eq(1)
    end
  end
end
