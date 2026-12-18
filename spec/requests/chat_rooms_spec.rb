require 'rails_helper'

RSpec.describe "ChatRooms", type: :request do
  describe "GET /index" do
    pending "add some examples (or delete) #{__FILE__}"
  end

  describe 'GET /users/chat_rooms/:id' do
    let(:chat_room) { create(:chat_room) }
    let(:viewer) { create(:user, tenant: chat_room.tenant, confirmed_at: '2020-01-01') }

    before(:each) do
      create(:chat_room_user, chat_room: chat_room, user: viewer)
      create(:chat_room_user, chat_room: chat_room)
      sign_in viewer
    end

    it '届いたメッセージの見た目を選べるように、自分の ID を画面に持たせること' do
      get users_chat_room_path(chat_room)
      expect(response.body).to include %(data-current-user-id="#{viewer.id}")
    end

    it '相手のメッセージの横に、自分ではなく相手の画像を出すこと' do
      partner = chat_room.chat_room_users.where.not(user: viewer).first.user
      create(:profile, user: partner).image.attach(fixture_file_upload(Rails.root.join('spec', 'fixtures', 'files', 'test1.png'), 'image/png'))
      create(:chat_message, chat_room: chat_room, user: partner)
      get users_chat_room_path(chat_room)
      expect(response.body).to include 'test1.png'
    end
  end

  describe 'GET /users/chat_rooms/:id（相手がいないルーム）' do
    let(:chat_room) { create(:chat_room) }
    let(:viewer) { create(:user, tenant: chat_room.tenant, confirmed_at: '2020-01-01') }

    before(:each) do
      create(:chat_room_user, chat_room: chat_room, user: viewer)
      sign_in viewer
    end

    it 'エラー画面にせず、一覧に戻ること' do
      get users_chat_room_path(chat_room)
      expect(response).to redirect_to(users_profiles_path)
    end
  end
end
