module Candidates
  class Registration
    module Steps
      class SubjectAndDateInformation
        include Common

        attribute :bookings_placement_date_id, :integer
        attribute :bookings_subject_id, :integer

        validates :bookings_placement_date_id, presence: true
        validate :placement_date_belongs_to_school, if: -> { bookings_placement_date_id }
        validates :bookings_subject_id, presence: true, if: :subject_specific_date?
        validate :subject_offered_on_date, if: -> { subject_specific_date? && bookings_subject_id }

        def self.permitted_params
          %i[bookings_placement_date_id bookings_subject_id date_and_subject_ids]
        end

        def placement_date
          @placement_date ||= wizard.school.bookings_placement_dates.find_by(id: bookings_placement_date_id)
        end

        def date_and_subject_ids=(pair)
          self.bookings_placement_date_id, self.bookings_subject_id = pair.to_s.split('_')
        end

        def date_and_subject_ids
          [bookings_placement_date_id, bookings_subject_id].compact.join('_')
        end

        def primary_placement_dates
          @primary_placement_dates ||= wizard.school.bookings_placement_dates.primary.in_date_order.map do |date|
            PlacementDateOption.new(date.id, date.date.to_formatted_s(:govuk), date.duration, date.date,
              date.virtual, date.supports_subjects)
          end
        end

        def secondary_placement_dates_grouped_by_date
          @secondary_placement_dates_grouped_by_date ||= wizard.school.bookings_placement_dates
            .secondary
            .in_date_order
            .eager_load(placement_date_subjects: :bookings_subject)
            .flat_map { |date| PlacementDateOption.for_secondary_date(date) }
            .group_by(&:date)
        end

        def primary_and_secondary_dates?
          has_primary_and_secondary_dates?
        end

        def has_primary_dates?
          primary_placement_dates.any?
        end

        def has_secondary_dates?
          secondary_placement_dates_grouped_by_date.any?
        end

        def has_primary_and_secondary_dates?
          has_primary_dates? && has_secondary_dates?
        end

      private

        def subject_specific_date?
          placement_date&.subject_specific?
        end

        def placement_date_belongs_to_school
          errors.add :bookings_placement_date_id, :invalid unless placement_date
        end

        def subject_offered_on_date
          return if Bookings::PlacementDateSubject.exists?(bookings_placement_date_id: bookings_placement_date_id, bookings_subject_id: bookings_subject_id)

          errors.add :bookings_subject_id, :invalid
        end
      end
    end
  end
end
