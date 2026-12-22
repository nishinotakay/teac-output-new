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

  it '受け取った人用の見た目には、受け取った人ではなく送った人の画像を出すこと' do
    create(:profile, user: sender).image.attach(fixture_file_upload(Rails.root.join('spec', 'fixtures', 'files', 'test1.png'), 'image/png'))
    described_class.perform_now(chat_message)
    payload = JSON.parse(ActionCable.server.pubsub.broadcasts(ChatRoomChannel.broadcasting_for(chat_room)).last)
    expect(payload['receiver_html']).to include '/rails/active_storage/blobs/', 'test1.png'
    expect(payload['receiver_html']).not_to include 'example.org'
  end

  context '相手がいないルーム' do
    let(:lonely_room) { create(:chat_room) }
    let(:lonely_message) do
      lonely_sender = create(:chat_room_user, chat_room: lonely_room).user
      create(:chat_message, chat_room: lonely_room, user: lonely_sender)
    end

    it '失敗せず、送った人用の見た目だけを配ること' do
      described_class.perform_now(lonely_message)
      payload = JSON.parse(ActionCable.server.pubsub.broadcasts(ChatRoomChannel.broadcasting_for(lonely_room)).last)
      expect(payload['sender_html']).to include lonely_message.content
      expect(payload['receiver_html']).to be_nil
    end
  end
end
