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
end
