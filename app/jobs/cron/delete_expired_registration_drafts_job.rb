class Cron::DeleteExpiredRegistrationDraftsJob < ApplicationJob
  def perform
    expired = Candidates::RegistrationDraft.expired
    oldest_expiry = expired.minimum(:expires_at)
    deleted_count = expired.in_batches.delete_all
    oldest_age = oldest_expiry ? (Time.current - oldest_expiry).to_i : 0

    Rails.logger.info("Registration draft cleanup: deleted=#{deleted_count} oldest_expiry_age_seconds=#{oldest_age}")
  end
end
