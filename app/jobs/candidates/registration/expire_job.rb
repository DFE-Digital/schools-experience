module Candidates
  class Registration
    class ExpireJob < ApplicationJob
      def perform
        Registration.expired.in_batches(of: 500).delete_all
      end
    end
  end
end
