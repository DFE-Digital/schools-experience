require "rails_helper"

describe Schools::IdTokenVerifier do
  subject(:verifier) { described_class.new(issuer: issuer, client_id: client_id) }

  let(:host) { "oidc.example.com" }
  let(:issuer) { "https://#{host}" }
  let(:client_id) { "se-test" }
  let(:nonce) { "abc123" }
  let(:rsa_key) { OpenSSL::PKey::RSA.generate(2048) }
  let(:jwk) { JSON::JWK.new(rsa_key.public_key, kid: "key-1") }
  let(:claims) do
    { iss: issuer, sub: "user-1", aud: client_id, exp: 5.minutes.from_now.to_i, iat: Time.zone.now.to_i, nonce: nonce }
  end
  let(:signing_key) { rsa_key }
  let(:id_token) do
    jwt = JSON::JWT.new(claims)
    jwt.kid = "key-1"
    jwt.sign(signing_key, :RS256).to_s
  end

  before do
    stub_request(:get, "https://#{host}/.well-known/openid-configuration")
      .to_return(
        status: 200,
        headers: { "Content-Type" => "application/json" },
        body: {
          issuer: issuer,
          authorization_endpoint: "#{issuer}/auth",
          jwks_uri: "#{issuer}/certs",
          response_types_supported: %w[code],
          subject_types_supported: %w[public],
          id_token_signing_alg_values_supported: %w[RS256]
        }.to_json
      )
    stub_request(:get, "#{issuer}/certs")
      .to_return(status: 200, headers: { "Content-Type" => "application/json" }, body: { keys: [jwk] }.to_json)
  end

  it "accepts a correctly signed token for this client and nonce" do
    expect(verifier.verify!(id_token, nonce: nonce)).to be true
  end

  context "when the provider issuer includes the default HTTPS port" do
    let(:issuer) { "https://#{host}:443" }

    it "accepts a token matching the provider's exact issuer" do
      expect(verifier.verify!(id_token, nonce: nonce)).to be true
    end

    context "when discovery advertises a different issuer" do
      before do
        stub_request(:get, "https://#{host}/.well-known/openid-configuration")
          .to_return(
            status: 200,
            headers: { "Content-Type" => "application/json" },
            body: {
              issuer: "https://another-provider.example.com",
              authorization_endpoint: "#{issuer}/auth",
              jwks_uri: "#{issuer}/certs",
              response_types_supported: %w[code],
              subject_types_supported: %w[public],
              id_token_signing_alg_values_supported: %w[RS256]
            }.to_json
          )
      end

      it "rejects the discovery response before fetching signing keys" do
        expect { verifier.verify!(id_token, nonce: nonce) }
          .to raise_error(described_class::VerificationFailed, /DiscoveryFailed/)
        expect(WebMock).not_to have_requested(:get, "#{issuer}/certs")
      end
    end
  end

  shared_examples "a rejected token" do
    it "raises VerificationFailed" do
      expect { verifier.verify!(id_token, nonce: nonce) }
        .to raise_error(described_class::VerificationFailed)
    end
  end

  context "when the nonce does not match" do
    let(:claims) { super().merge(nonce: "other") }

    it_behaves_like "a rejected token"
  end

  context "when the audience is another client" do
    let(:claims) { super().merge(aud: "someone-else") }

    it_behaves_like "a rejected token"
  end

  context "when the issuer is different" do
    let(:claims) { super().merge(iss: "https://evil.example.com") }

    it_behaves_like "a rejected token"
  end

  context "when the token has expired" do
    let(:claims) { super().merge(exp: 1.minute.ago.to_i) }

    it_behaves_like "a rejected token"
  end

  context "when the token is signed with an unknown key" do
    let(:signing_key) { OpenSSL::PKey::RSA.generate(2048) }

    it_behaves_like "a rejected token"
  end

  context "when the token is not signed" do
    let(:id_token) { JSON::JWT.new(claims).to_s }

    it_behaves_like "a rejected token"
  end

  context "when the id_token is missing" do
    let(:id_token) { nil }

    it_behaves_like "a rejected token"
  end

  context "when no nonce was issued" do
    it "raises VerificationFailed" do
      expect { verifier.verify!(id_token, nonce: nil) }
        .to raise_error(described_class::VerificationFailed)
    end
  end
end
