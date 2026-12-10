class Cron::SyncSchoolsJob < ApplicationJob
  # GSE Solid Queue Pilot U3; remove in PR 3 when the global adapter switches.
  self.queue_adapter = :solid_queue

  queue_as :low_priority

  def perform
    Bookings::SchoolSync.new.sync
  end
end
