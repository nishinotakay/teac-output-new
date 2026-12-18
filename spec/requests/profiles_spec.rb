require 'rails_helper'

RSpec.describe 'Profiles', type: :request do
  describe '[Action test]' do
    let(:user) { FactoryBot.create(:user, :a) }

    before(:each) do
      user.confirm
      sign_in user
    end

    context 'new' do
      it 'access by user' do
        get new_users_profile_path
        expect(response).to have_http_status(:ok)
      end

      it 'show' do
        profile = create(:profile, user: user, learning_start: '2020/01/01')
        get users_profile_path(profile)
        expect(response).to have_http_status(:ok)
      end
    end
  end
end
