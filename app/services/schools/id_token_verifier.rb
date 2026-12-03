module Schools
  # Validates the OIDC ID token returned by DfE Sign-in: the signature (against
  # the provider's published keys), issuer, audience, expiry and the nonce we
  # issued when starting the login.
  class IdTokenVerifier
    class VerificationFailed < StandardError; end

    def initialize(host:, client_id:)
      @host = host
      @client_id = client_id
    end

    def verify!(id_token, nonce:)
      raise VerificationFailed, "id_token or nonce missing" if id_token.blank? || nonce.blank?

      config = OpenIDConnect::Discovery::Provider::Config.discover!("https://#{@host}")
      token = OpenIDConnect::ResponseObject::IdToken.decode(id_token, config)
      token.verify!(issuer: config.issuer, client_id: @client_id, nonce: nonce)
    # InvalidToken inherits from Exception, so it must be listed explicitly
    rescue StandardError, OpenIDConnect::ResponseObject::IdToken::InvalidToken => e
      raise e if e.is_a?(VerificationFailed)

      raise VerificationFailed, "#{e.class}: #{e.message}"
    end
  end
end
