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

  describe '本人以外のプロフィール' do
    let(:other_profile) { create(:profile, hobby: '読書') }

    it 'プロフィール未登録でも、他人の編集画面を開くと一覧に戻ること' do
      get edit_users_profile_path(other_profile)
      expect(response).to redirect_to(users_profiles_path)
    end

    it '更新しようとすると一覧に戻り、内容も持ち主も変わらないこと' do
      owner_id = other_profile.user_id
      patch users_profile_path(other_profile), params: { profile: { hobby: '書き換え' } }
      expect(response).to redirect_to(users_profiles_path)
      other_profile.reload
      expect(other_profile.hobby).to eq('読書')
      expect(other_profile.user_id).to eq(owner_id)
    end

    it '削除しようとすると一覧に戻り、プロフィールが残ること' do
      delete users_profile_path(other_profile)
      expect(response).to redirect_to(users_profiles_path)
      expect(Profile.exists?(other_profile.id)).to be(true)
    end
  end

  describe 'DELETE /users/profiles/:id' do
    it '自分のプロフィールなら削除でき、一覧に戻ること' do
      profile = create(:profile, user: user)
      delete users_profile_path(profile)
      expect(response).to redirect_to(users_profiles_path)
      expect(Profile.exists?(profile.id)).to be(false)
    end
  end
end
