class LoginPasscodeMailer < ApplicationMailer
  default from: 'tech_video@gmail.com'

  def passcode(recipient_email:, raw_passcode:)
    @raw_passcode = raw_passcode
    mail(to: recipient_email, subject: '【テックプット】ログイン用パスコード')
  end
end
