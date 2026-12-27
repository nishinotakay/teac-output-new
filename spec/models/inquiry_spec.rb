require 'rails_helper'

RSpec.describe Inquiry, type: :model do
  describe '新規登録' do
    let(:inquiry) { build(:inquiry) }
    context "問い合わせ新規登録で指定文字数以下を入力した場合" do
      it "件名を80文字以下で入力するとバリデーションが通る。" do
        inquiry.subject = Faker::Lorem.characters(number: 80)
        expect(inquiry).to be_valid
      end
      it "内容を800文字以下で入力するとバリデーションが通る。" do
        inquiry.content = Faker::Lorem.characters(number: 800)
        expect(inquiry).to be_valid
      end
    end
    context "問い合わせ新規登録で指定文字数以上を入力した場合" do
      context "件名を81文字以上入力した場合" do
        it "バリデーションが通らない。" do
          inquiry.subject = Faker::Lorem.characters(number: 81)
          expect(inquiry).to_not be_valid
        end
      end
      context "内容を801文字以上入力した場合" do
        it "バリデーションが通らない。" do
          inquiry.content = Faker::Lorem.characters(number: 801)
          expect(inquiry).to_not be_valid
        end
      end
    end
  end

  describe '表示・非表示の絞り込み' do
    let!(:visible_inquiry) { create(:inquiry, hidden: false) }
    let!(:hidden_inquiry) { create(:inquiry, hidden: true) }
    let(:sort_and_filter) { Inquiry.sort_and_filter(flt_hidden: hidden_option) }
    let(:result) { Inquiry.hidden_params(sort_and_filter) }

    context '「表示」を選んだ場合' do
      let(:hidden_option) { '1' }

      it '表示の問い合わせだけが1つ目に入る' do
        expect(result.first).to contain_exactly(visible_inquiry)
      end
    end

    context '「非表示」を選んだ場合' do
      let(:hidden_option) { '2' }

      it '非表示の問い合わせだけが2つ目に入る' do
        expect(result.second).to contain_exactly(hidden_inquiry)
      end
    end

    context '「全表示」を選んだ場合' do
      let(:hidden_option) { '3' }

      it '表示と非表示の両方が3つ目に入る' do
        expect(result.third).to contain_exactly(visible_inquiry, hidden_inquiry)
      end
    end

    context '何も選ばない場合' do
      let(:hidden_option) { nil }

      it '表示の問い合わせだけが1つ目に入る' do
        expect(result.first).to contain_exactly(visible_inquiry)
      end
    end
  end
  
  describe '作成時の自動入力' do
    let(:student) { create(:user) }

    it '旧画面と同じく件名と内容だけで作ると、受講生のテナントと最終メッセージ日時が入る' do
      inquiry = student.inquiries.create!(subject: '件名', content: '内容')

      expect(inquiry.tenant).to eq student.tenant
      expect(inquiry.last_message_at).to be_present
      expect(inquiry).to be_unanswered
    end
  end

  describe '上限を超える既存データ' do
    let(:inquiry) { create(:inquiry) }

    before { inquiry.update_column(:subject, 'あ' * 81) }

    it '非表示の切り替えは保存できる' do
      expect(inquiry.update(hidden: true)).to be true
    end

    it '件名を81文字に変えると保存できない' do
      expect(inquiry.update(subject: 'い' * 81)).to be false
    end
  end

  describe 'テナントでの絞り込み' do
    let!(:own_inquiry) { create(:inquiry) }
    let!(:other_tenant_inquiry) { create(:inquiry) }

    after { Current.reset }

    it 'Current.tenant があると、そのテナントの問い合わせだけが見える' do
      Current.tenant = own_inquiry.tenant
      expect(Inquiry.all).to contain_exactly(own_inquiry)
    end

    it 'Current.tenant が無いと全件が見える' do
      expect(Inquiry.all).to contain_exactly(own_inquiry, other_tenant_inquiry)
    end
  end
end
