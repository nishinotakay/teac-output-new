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
  end
end
