import consumer from "./consumer"

if(/chat_rooms\/\d+/.test(location.pathname)) { // ルームの画面（/chat_rooms/:id）だけで、そのルームを購読する。
  const chatRoomId = location.pathname.match(/chat_rooms\/(\d+)/)[1];
  const appChatRoom = consumer.subscriptions.create({ channel: "ChatRoomChannel", chat_room_id: chatRoomId }, {
    connected() {
      // これはWebSocketの通信の状態を表すオブジェクト属性の一つ。サーバー上でサブスクリプションを使用する準備ができたら呼び出される。使用用途の詳細は Railsガイド7.1 みて。今後使えそう
    },
  
    disconnected() {
      // サブスクリプションがサーバーによって終了されたときに呼び出されます
    },
  
    received(data) {
      const chatMessages = document.getElementById('chat-messages');
      const sentByMe = String(data['sender_id']) === chatMessages.dataset.currentUserId;
      chatMessages.insertAdjacentHTML('beforeend', sentByMe ? data['sender_html'] : data['receiver_html']);
    },
  
    speak: function(chat_message, chat_room_id) { // ここでspeakというカスタム関数を定義
      return this.perform('speak', { chat_message: chat_message, chat_room_id: chat_room_id });
    } // this.performの引数 'speak' はapp/channels/chat_room_channel.rbのspeakアクションを指定している。
  });
  
  $(document).on("keydown", ".chat-room-message-form-textarea", function(e) {
    if (e.keyCode === 13 && !e.shiftKey) { // Shiftキーが押されていないことを確認
      e.preventDefault(); // デフォルトのフォーム送信を阻止する実装

      const messageText = e.target.value;
      if (messageText.match(/^\s*$/)) {
        // 空白でエンターが押された場合は改行を行う
        e.target.value += "\n";
      } else {
        // テキストが入力されている場合はメッセージを送信
        const chat_room_id = $(this).data('chat_room_id');
        appChatRoom.speak(messageText, chat_room_id);
        e.target.value = ''; // テキストエリアをクリア
      }
    }
  });
}
