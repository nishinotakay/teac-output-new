require 'rails_helper'

RSpec.describe '受講生のアカウント登録のルート' do
  it '新規登録の画面と登録は残る' do
    expect(get: '/users/sign_up').to route_to('users/registrations#new')
    expect(post: '/users').to route_to('users/registrations#create')
  end

  it 'アカウント編集・更新・削除のルートは無い' do
    expect(get: '/users/edit').not_to be_routable
    expect(patch: '/users').not_to be_routable
    expect(put: '/users').not_to be_routable
    expect(delete: '/users').not_to be_routable
  end
end
