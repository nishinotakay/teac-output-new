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

  describe '並び替え' do
    before do
      @inquiry1 = FactoryBot.create(:inquiry, :first_inquiry)
      @inquiry2 = FactoryBot.create(:inquiry, :second_inquiry)
      @inquiry3 = FactoryBot.create(:inquiry, :third_inquiry)
    end

    subject { Inquiry.apply_sort_and_filter(Inquiry.all, params) }

    context '件名の並び替えをする時' do
      context '五十音順(ASC)の場合' do
        let(:params) { { order: { subject: 'ASC' }, filter: {} } }
        it '昇順になる' do
          is_expected.to eq([@inquiry1, @inquiry2, @inquiry3])
        end
      end
    end
    context '逆順(DESC)の場合' do
      let(:params) { { order: { subject: 'DESC' }, filter: {} } }
      it '降順になる' do
        is_expected.to eq([@inquiry3, @inquiry2, @inquiry1])
      end
    end

    context '内容の並び替えをする時' do
      context '五十音順(ASC)の場合' do
        let(:params) { { order: { content: 'ASC' }, filter: {} } }
        it '昇順になる' do
          is_expected.to eq([@inquiry1, @inquiry2, @inquiry3])
        end
      end
      context '逆順(DESC)の場合' do
        let(:params) { { order: { content: 'DESC' }, filter: {} } }
        it '降順になる' do
          is_expected.to eq([@inquiry3, @inquiry2, @inquiry1])
        end
      end
    end
    context '作成日時の並び替えをする時' do
      context '五十音順(ASC)の場合' do
        let(:params) { { order: { created_at: 'ASC' }, filter: {} } }
        it '昇順になる' do
          is_expected.to eq([@inquiry1, @inquiry2, @inquiry3])
        end
      end
      context '逆順(DESC)の場合' do
        let(:params) { { order: { created_at: 'DESC' }, filter: {} } }
        it '降順になる' do
          is_expected.to eq([@inquiry3, @inquiry2, @inquiry1])
        end
      end
    end
  end

  describe '問い合わせ一覧の表示・非表示' do
    context '検索機能で「表示」を選択した場合' do
      let(:params) { { filter: { hidden: "1" } } }
      let!(:inquiry_visible) { FactoryBot.create(:inquiry, hidden: false) }
      let(:result) { Inquiry.get_inquiries(params) }
      it '「表示」と設定された問い合わせのみ表示される' do
        expect(result.first).to include(inquiry_visible)
      end
    end
    context '検索機能で「非表示」を選択した場合' do
      let(:params) { { filter: { hidden: "2" } } }
      let!(:inquiry_hidden) { FactoryBot.create(:inquiry, hidden: true) }
      let(:result) { Inquiry.get_inquiries(params) }
      it '「非表示」と設定された問い合わせのみ表示される' do
        expect(result.second).to include(inquiry_hidden)
      end
    end
    context '検索機能で「全表示」を選択した場合' do
      let(:params) { { filter: { hidden: "3" } } }
      let!(:inquiry_both) { FactoryBot.create(:inquiry, hidden: [true, false]) }
      let(:result) { Inquiry.get_inquiries(params) }
      it '「表示」「非表示」共に表示される' do
        expect(result.third).to include(inquiry_both)
      end
    end

    describe "検索機能" do
      let!(:inquiry1) { FactoryBot.create(:inquiry, subject: "テスト問い合わせ1", content: "問い合わせ1の内容", created_at: "2023-08-01") }
      let!(:inquiry2) { FactoryBot.create(:inquiry, subject: "テスト問い合わせ2", content: "問い合わせ2の特定の内容", created_at: "2023-08-01") }
      let!(:inquiry3) { FactoryBot.create(:inquiry, subject: "異なる問い合わせ", content: "問い合わせ3", created_at: "2023-08-03") }
      context "件名を検索する場合" do
        context "完全一致する時" do
          it "一致した値が返ること" do
            result = Inquiry.apply_sort_and_filter(Inquiry.all, { filter: { subject: "テスト問い合わせ1" } })
            expect(result).to contain_exactly(inquiry1)
          end
        end
        context "部分一致する時" do
          it "一致した値が返ること" do
            result = Inquiry.apply_sort_and_filter(Inquiry.all, { filter: { subject: "テスト" } })
            expect(result).to contain_exactly(inquiry1, inquiry2)
          end
        end
        context "一致する値が存在しない時" do
          it "空の配列が返ること" do
            result = Inquiry.apply_sort_and_filter(Inquiry.all, { filter: { subject: "存在しない問い合わせ" } })
            expect(result).to be_empty
          end
        end
      end
      context "内容を検索する場合" do
        context "完全一致する時" do
          it "一致した値が返ること" do
            result = Inquiry.apply_sort_and_filter(Inquiry.all, { filter: { content: "内容" } })
            expect(result).to contain_exactly(inquiry1, inquiry2)
          end
        end
        context "部分一致する時" do
          it "一致した値が返ること" do
            result = Inquiry.apply_sort_and_filter(Inquiry.all, { filter: { content: "問い合わせ3" } })
            expect(result).to contain_exactly(inquiry3)
          end
        end
        context "一致する値が存在しない時" do
          it "空の配列が返ること" do
            result = Inquiry.apply_sort_and_filter(Inquiry.all, { filter: { content: "存在しない問い合わせ" } })
            expect(result).to be_empty
          end
        end
      end
      context "作成日時を検索する場合" do 
        context "完全一致する時" do
          it "一致した値が返ること" do
            result = Inquiry.apply_sort_and_filter(Inquiry.all, { filter: { created_at: "2023-08-01" } })
            expect(result).to contain_exactly(inquiry1, inquiry2)
          end
        end
        context "一致する値が存在しない時" do
          it "空の配列が返ること" do
            result = Inquiry.apply_sort_and_filter(Inquiry.all, { filter: { created_at: "2023-01-01" } })
            expect(result).to be_empty
          end
        end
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
