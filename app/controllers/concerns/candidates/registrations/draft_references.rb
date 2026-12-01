module Candidates
  module Registrations
    module DraftReferences
      extend ActiveSupport::Concern

    protected

      def registration_draft_generation
        session[:registration_draft_generation] ||= SecureRandom.hex(16)
      end

      def clear_registration_draft_references!
        session[:registration_draft_generation] = SecureRandom.hex(16)
        session.delete(:registrations)
        cookies.to_h.each_key do |name|
          cookies.delete(name, path: "/") if name.start_with?("candidates_registration_")
        end
        @current_registration = nil
        @current_registration_draft = nil
      end
    end
  end
end
