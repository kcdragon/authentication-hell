module WebauthnCeremony
  extend ActiveSupport::Concern

  private

  def credential_param
    params.require(:credential).to_unsafe_h
  end

  def webauthn_relying_party
    if Rails.configuration.x.webauthn.follows_request_origin
      request_origin_relying_party
    else
      WebAuthn.configuration.relying_party
    end
  end

  def request_origin_relying_party
    WebAuthn.configuration.relying_party.dup.tap do |relying_party|
      relying_party.allowed_origins = [ request.base_url ]
    end
  end

  def store_credential(user, webauthn_credential, nickname)
    user.webauthn_credentials.create!(
      external_id: webauthn_credential.id,
      public_key:  webauthn_credential.public_key,
      sign_count:  webauthn_credential.sign_count,
      nickname:    nickname
    )
  end
end
