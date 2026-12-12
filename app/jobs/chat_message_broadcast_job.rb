class ChatMessageBroadcastJob < ApplicationJob
  queue_as :default

  def perform(chat_message)
    sender = chat_message.user
    receiver = find_chat_room_user(chat_message.chat_room, sender)
    # 送った人と受け取った人で見た目（左右・アイコン）が違うため、両方を作って配り、画面の側で選ぶ。
    ChatRoomChannel.broadcast_to chat_message.chat_room, {
      sender_id:     sender.id,
      sender_html:   render_chat_message(chat_message, sender),
      receiver_html: render_chat_message(chat_message, receiver)
    }
  end

  private

    def render_chat_message(chat_message, viewer)
      ApplicationController.renderer.render(
        partial: 'users/chat_messages/chat_message',
        locals:  { chat_message: chat_message, current_user: viewer },
        assigns: { user_profile_image: viewer.profile&.image.presence || 'user_default.png' }
      )
    end

    def find_chat_room_user(chat_room, current_user)
      chat_room.chat_room_users.where.not(user_id: current_user.id).first.user
    end
end
