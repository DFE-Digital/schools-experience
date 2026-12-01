module GitisAuthentication
  extend ActiveSupport::Concern
  include GitisAccess
  include Candidates::Registrations::DraftReferences

  class UnauthorizedCandidate < RuntimeError; end

  class UnconfirmedCandidate < RuntimeError; end

  class InvalidContact < RuntimeError; end

  included do
    rescue_from UnauthorizedCandidate, with: -> { redirect_to candidates_signin_path }
  end

protected

  def current_contact
    return nil unless session[:gitis_contact]

    GetIntoTeachingApiClient::SchoolsExperienceSignUp.build_from_hash(session[:gitis_contact])
  end

  def current_contact=(contact)
    raise InvalidContact unless contact.is_a?(GetIntoTeachingApiClient::SchoolsExperienceSignUp)

    previous_candidate_id = current_contact&.candidate_id || session[:registration_draft_candidate_id]
    if previous_candidate_id && previous_candidate_id != contact.candidate_id
      Rails.logger.warn "Signed in Candidate overwritten - #{previous_candidate_id} to #{contact.candidate_id}"
      delete_registration_sessions!
    end

    contact.tap do |c|
      session[:gitis_contact] = c.to_hash
      session[:registration_draft_candidate_id] = c.candidate_id
    end
  end

  def current_candidate
    return nil unless current_contact

    @current_candidate ||=
      Bookings::Candidate.confirmed.find_by_gitis_contact(current_contact)
  end

  def candidate_signed_in?
    !current_candidate.nil?
  end

  def current_candidate=(candidate)
    raise UnconfirmedCandidate unless candidate.confirmed?

    self.current_contact = candidate.gitis_contact ||
      assign_gitis_contact(candidate).gitis_contact

    @current_candidate = candidate
  end

  def authenticate_user!
    current_candidate || raise(UnauthorizedCandidate)
  end

  def sign_candidate_out
    contact = current_contact
    session[:registration_draft_candidate_id] = contact.candidate_id if contact
    session[:gitis_contact] = nil
  end

  def delete_registration_sessions!
    clear_registration_draft_references!
    @current_candidate = nil
  end
end
