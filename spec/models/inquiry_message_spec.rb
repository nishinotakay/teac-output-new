require 'rails_helper'

RSpec.describe InquiryMessage do
  let(:student) { create(:user) }
  let(:teacher) { create(:admin, tenant: student.tenant) }
  let(:inquiry) { create(:inquiry, user: student) }

  describe '#sender_name' do
    it '送信者の名前を返す' do
      message = create(:inquiry_message, inquiry: inquiry, sender: teacher)

      expect(message.sender_name).to eq teacher.name
    end

    it '送信した講師が削除されていたら「削除された講師」を返す' do
      message = create(:inquiry_message, inquiry: inquiry, sender: teacher)
      teacher.destroy!

      expect(message.reload.sender_name).to eq '削除された講師'
    end
  end

  describe '送信できる人' do
    it '問い合わせた本人は送信できる' do
      expect(build(:inquiry_message, inquiry: inquiry, sender: student)).to be_valid
    end

    it '同じテナントの講師は送信できる' do
      expect(build(:inquiry_message, inquiry: inquiry, sender: teacher)).to be_valid
    end

    it '同じテナントの別の受講生は送信できない' do
      other_student = create(:user, tenant: student.tenant)
      expect(build(:inquiry_message, inquiry: inquiry, sender: other_student)).not_to be_valid
    end

    it '他テナントの講師は送信できない' do
      other_tenant_teacher = create(:admin)
      expect(build(:inquiry_message, inquiry: inquiry, sender: other_tenant_teacher)).not_to be_valid
    end
  end

  describe '本文' do
    it '800文字は送信できる' do
      expect(build(:inquiry_message, inquiry: inquiry, content: 'a' * 800)).to be_valid
    end

    it '801文字は送信できない' do
      expect(build(:inquiry_message, inquiry: inquiry, content: 'a' * 801)).not_to be_valid
    end

    it '空白だけは送信できない' do
      expect(build(:inquiry_message, inquiry: inquiry, content: '   ')).not_to be_valid
    end
  end

  describe '送信後の問い合わせ' do
    it '講師が返信すると、未対応が対応中になり最終メッセージ日時が更新される' do
      message = create(:inquiry_message, inquiry: inquiry, sender: teacher)

      expect(inquiry.reload).to be_in_progress
      expect(inquiry.last_message_at).to be_within(1.second).of(message.created_at)
    end

    it '未対応の問い合わせに受講生が送っても、未対応のまま' do
      create(:inquiry_message, inquiry: inquiry, sender: student)
      expect(inquiry.reload).to be_unanswered
    end

    it '完了の問い合わせに受講生が送ると、対応中に戻る' do
      inquiry.closed!
      create(:inquiry_message, inquiry: inquiry, sender: student)
      expect(inquiry.reload).to be_in_progress
    end

    it '完了の問い合わせに講師が送っても、完了のまま' do
      inquiry.closed!
      create(:inquiry_message, inquiry: inquiry, sender: teacher)
      expect(inquiry.reload).to be_closed
    end
  end
end
