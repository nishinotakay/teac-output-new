class ChatRoomChannel < ApplicationCable::Channel
  
  def subscribed
    @chat_room = current_user.chat_rooms.find_by(id: params[:chat_room_id])
    return reject if @chat_room.nil?

    stream_for @chat_room
  end

  def unsubscribed
    # Any cleanup needed when channel is unsubscribed
  end

  def speak(data)
    # ActionCable.server.broadcast 'chat_room_channel', {chat_message: data['chat_message']}
    ChatMessage.create!(
      content: data['chat_message'],
      user_id: current_user.id,
      chat_room_id: @chat_room.id
    )
  end
end
