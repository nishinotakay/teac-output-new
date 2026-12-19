require 'rails_helper'

RSpec.describe ChatRoomChannel do
  let(:chat_room) { create(:chat_room) }
  let(:member) { create(:chat_room_user, chat_room: chat_room).user }
  let(:outsider) { create(:user, tenant: chat_room.tenant) }

  before(:each) { create(:chat_room_user, chat_room: chat_room) }

  it '参加しているルームを開くと、そのルームの通り道だけを購読すること' do
    stub_connection current_user: member
    subscribe(chat_room_id: chat_room.id)
    expect(subscription).to be_confirmed
    expect(subscription).to have_stream_for(chat_room)
    expect(subscription).not_to have_stream_from('chat_room_channel')
  end

  it '参加していないルームは購読できないこと' do
    stub_connection current_user: outsider
    subscribe(chat_room_id: chat_room.id)
    expect(subscription).to be_rejected
  end

  it '送ったメッセージは、ブラウザから別のルーム ID が来ても購読中のルームに保存されること' do
    other_room = create(:chat_room, tenant: chat_room.tenant)
    create(:chat_room_user, chat_room: other_room, user: member)
    create(:chat_room_user, chat_room: other_room)
    stub_connection current_user: member
    subscribe(chat_room_id: chat_room.id)
    perform :speak, chat_message: 'こんにちは', chat_room_id: other_room.id
    expect(ChatMessage.last.chat_room).to eq(chat_room)
    expect(other_room.chat_messages).to be_empty
  end
end
