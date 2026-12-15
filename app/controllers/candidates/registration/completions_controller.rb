module Candidates
  class Registration
    class CompletionsController < ApplicationController
      include CurrentRegistration

      def show
        @school_name = @school.name
        render 'candidates/registrations/placement_requests/show'
      end
    end
  end
end
