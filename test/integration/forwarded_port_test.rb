require "test_helper"

class ForwardedPortTest < ActionDispatch::IntegrationTest
  FORWARDED_HOST = "localhost:51341"
  FORWARDED_ORIGIN = "http://#{FORWARDED_HOST}"

  setup { host! FORWARDED_HOST }

  test "redirects keep the forwarded port" do
    get game_path

    assert_redirected_to "#{FORWARDED_ORIGIN}/session/new"
  end

  test "absolute URLs in pages keep the forwarded port" do
    get new_session_path

    assert_select "form[action=?]", "#{FORWARDED_ORIGIN}/session"
  end

  test "sign-in redirects keep the forwarded port" do
    post session_path, params: { email_address: users(:one).email_address, password: "password" }

    assert_redirected_to "#{FORWARDED_ORIGIN}/onboarding"
  end

  test "passkeys verify against the forwarded origin when following the request origin" do
    user = users(:passwordless)
    client = passkey_client_for(user, origin: FORWARDED_ORIGIN)

    with_webauthn_following_request_origin(true) do
      assert_with_passkey(client, options_webauthn_authentication_path, webauthn_authentication_path,
        user_handle: user.webauthn_id)
    end

    assert_response :success
    assert_equal "#{FORWARDED_ORIGIN}/onboarding", response.parsed_body["redirect"]
  end

  test "passkeys from another origin are rejected when not following the request origin" do
    user = users(:passwordless)
    client = passkey_client_for(user, origin: FORWARDED_ORIGIN)

    with_webauthn_following_request_origin(false) do
      assert_with_passkey(client, options_webauthn_authentication_path, webauthn_authentication_path,
        user_handle: user.webauthn_id)
    end

    assert_response :unprocessable_entity
  end

  private

  def with_webauthn_following_request_origin(enabled)
    original = Rails.configuration.x.webauthn.follows_request_origin
    Rails.configuration.x.webauthn.follows_request_origin = enabled
    yield
  ensure
    Rails.configuration.x.webauthn.follows_request_origin = original
  end

  def passkey_client_for(user, origin:)
    user.update!(webauthn_id: WebAuthn.generate_user_id) if user.webauthn_id.blank?
    client = WebAuthn::FakeClient.new(origin)
    relying_party = WebAuthn::RelyingParty.new(allowed_origins: [ origin ])

    options = relying_party.options_for_registration(
      user: { id: user.webauthn_id, name: user.email_address, display_name: user.username }
    )
    created = relying_party.verify_registration(client.create(challenge: options.challenge, user_verified: true), options.challenge)
    user.webauthn_credentials.create!(
      external_id: created.id, public_key: created.public_key, sign_count: created.sign_count, nickname: "Forwarded"
    )
    client
  end
end
