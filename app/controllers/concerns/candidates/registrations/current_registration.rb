module Candidates
  module Registrations
    module CurrentRegistration
      extend ActiveSupport::Concern
      include DraftReferences

      class DraftExpired < StandardError; end

      included do
        rescue_from DraftExpired, with: -> { render "shared/session_expired" }
      end

      def current_registration
        @current_registration ||= begin
          draft = current_registration_draft
          remember_registration_draft if draft.persisted?
          draft.registration_session(current_contact)
        end
      end

      def persist(model)
        current_registration_draft.save_step!(model)
        current_registration.to_h.replace(current_registration_draft.registration_session.to_h)
        remember_registration_draft
      rescue ActiveRecord::RecordNotFound
        raise DraftExpired
      end

    private

      def persist_registration!
        registration = current_registration
        draft = current_registration_draft

        draft.with_lock do
          if draft.persisted?
            raise DraftExpired unless draft.expires_at.future?

            fresh_registration = draft.registration_session(current_contact)
            if registration.pending_email_confirmation? && !draft.completed?
              fresh_registration.flag_as_pending_email_confirmation!
            end
            registration.to_h.replace(fresh_registration.to_h)
          end
          draft.save_registration!(registration)
        end
        remember_registration_draft
      end

      def current_registration_draft
        @current_registration_draft ||= begin
          session.delete(:registrations)
          generation = registration_draft_generation
          reference = cookies.signed[registration_draft_cookie_name]
          draft = if reference.is_a?(Hash) && reference["generation"] == generation
                    Candidates::RegistrationDraft.active.find_by(id: reference["id"], urn: current_urn)
          end
          draft || Candidates::RegistrationDraft.new(urn: current_urn)
        end
      end

      def remember_registration_draft
        cookies.signed[registration_draft_cookie_name] = {
          value: { id: current_registration_draft.id, generation: registration_draft_generation },
          path: "/",
          httponly: true,
          same_site: :lax,
          secure: request.ssl?,
          expires: Rails.application.config.session_options.fetch(:expire_after).from_now
        }
      end

      def registration_draft_cookie_name
        "candidates_registration_#{current_urn}"
      end

      def current_urn
        params[:school_id]
      end
    end
  end
end
