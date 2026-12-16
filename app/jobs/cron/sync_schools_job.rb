class Cron::SyncSchoolsJob < ApplicationJob
  queue_as :low_priority

  def perform
    Bookings::SchoolSync.new.sync
  end
end
