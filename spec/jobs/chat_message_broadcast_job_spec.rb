require 'rails_helper'

RSpec.describe ChatMessageBroadcastJob do
  let(:chat_room) { create(:chat_room) }
  let(:sender) { create(:chat_room_user, chat_room: chat_room).user }
  let!(:chat_message) do
    create(:chat_room_user, chat_room: chat_room)
    create(:chat_message, chat_room: chat_room, user: sender)
  end

  it 'メッセージを、そのルームの通り道にだけ配ること' do
    expect { described_class.perform_now(chat_message) }
      .to have_broadcasted_to(chat_room).from_channel(ChatRoomChannel)
    expect { described_class.perform_now(chat_message) }
      .not_to have_broadcasted_to('chat_room_channel')
  end

  it '送った人用と受け取った人用の見た目を、送った人の ID と一緒に配ること' do
    described_class.perform_now(chat_message)
    payload = JSON.parse(ActionCable.server.pubsub.broadcasts(ChatRoomChannel.broadcasting_for(chat_room)).last)
    expect(payload['sender_id']).to eq sender.id
    expect(payload['sender_html']).to include 'chat-message-current-user', chat_message.content
    expect(payload['receiver_html']).to include 'chat-message-partner', chat_message.content
  end
end
