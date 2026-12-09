require 'rails_helper'
require 'sidekiq/testing'

describe Candidates::Registrations::SendEmailConfirmationJob, type: :job do
  include ActiveJob::TestHelper
  include ActiveSupport::Testing::TimeHelpers
  include_context 'with a stubbed candidate school'

  let(:registration_session) { FactoryBot.build :registration_session }
  let(:uuid) { registration_session.uuid }
  let(:host) { 'www.example.com' }
  let(:template_id) { NotifyEmail::CandidateMagicLink.template_id }

  before do
    allow(SecureRandom).to receive(:urlsafe_base64) { uuid }
    allow(NotifyService.instance).to receive :send_email
    Candidates::Registrations::RegistrationStore.instance.store! \
      registration_session
  end

  after do
    # Clean up the registration cache
    Candidates::Registrations::RegistrationStore.instance.delete! uuid
  end

  def perform_solid_queue_job(process)
    dispatched = SolidQueue::ScheduledExecution.dispatch_next_batch(1)
    claimed_execution = SolidQueue::ReadyExecution.claim(['default'], 1, process.id).first
    expect(claimed_execution).to be_present,
      "No job claimed (dispatched=#{dispatched}, scheduled=#{SolidQueue::ScheduledExecution.count}, ready=#{SolidQueue::ReadyExecution.count})"
    claimed_execution.perform
  end

  def perform_scheduled_retry(process, active_job_id, delay)
    retry_job = SolidQueue::Job.find_by!(active_job_id: active_job_id, finished_at: nil)
    earliest_retry = delay.seconds.from_now
    latest_retry = earliest_retry + (delay.seconds * described_class.retry_jitter)
    expect(retry_job.scheduled_at).to be_between(earliest_retry, latest_retry)
    travel_to(retry_job.scheduled_at + 1.second)
    perform_solid_queue_job(process)
  end

  it 'uses the Solid Queue adapter' do
    expect(described_class.queue_adapter).to be_a(ActiveJob::QueueAdapters::SolidQueueAdapter)
  end

  it 'queues to Solid Queue without adding a Sidekiq job' do
    Sidekiq::Queues.clear_all

    Sidekiq::Testing.fake! do
      expect do
        described_class.perform_later uuid, host
      end.to change(SolidQueue::Job, :count).by(1)

      expect(Sidekiq::Queues.jobs_by_queue.values.flatten).to be_empty
    end
  ensure
    Sidekiq::Queues.clear_all
  end

  it 'does not log the registration identifier or host' do
    original_logger = Rails.logger
    log_output = StringIO.new
    Rails.logger = ActiveSupport::Logger.new(log_output)

    described_class.perform_later 'private-registration-id', 'private.example.com'

    expect(log_output.string).not_to include('private-registration-id', 'private.example.com')
  ensure
    Rails.logger = original_logger
  end

  it 'filters the registration identifier and host from Mission Control' do
    job = described_class.perform_later(uuid, host)
    solid_queue_job = SolidQueue::Job.find_by!(active_job_id: job.job_id)
    job_proxy = ActiveJob::JobProxy.new(solid_queue_job.arguments)
    rendered_arguments = Object.new.extend(MissionControl::Jobs::JobsHelper).job_arguments(job_proxy)

    expect(rendered_arguments).not_to include(uuid, host)
    expect(rendered_arguments).to include('[FILTERED]')
  end

  it 'retries through Solid Queue and reports only the final failure to Sentry' do
    registration_store = Candidates::Registrations::RegistrationStore
    allow(registration_store.instance).to receive(:retrieve!)
      .and_raise(Candidates::Registrations::RegistrationStore::SessionNotFound)
    allow(Sentry).to receive(:capture_exception)

    process = SolidQueue::Process.register(
      kind: 'Worker',
      pid: Process.pid,
      hostname: 'rspec',
      name: 'rspec-worker'
    )

    travel_to(Time.zone.local(2026, 1, 1, 12))

    begin
      job = described_class.perform_later(uuid, host)
      perform_solid_queue_job(process)
      perform_scheduled_retry(process, job.job_id, 3)
      expect(Sentry).not_to have_received(:capture_exception)

      expect { perform_scheduled_retry(process, job.job_id, 18) }
        .to raise_error(Candidates::Registrations::RegistrationStore::SessionNotFound)

      expect(Sentry).to have_received(:capture_exception).once

      failed_job = SolidQueue::Job.find_by!(active_job_id: job.job_id, finished_at: nil)
      expect(SolidQueue::Job.where(active_job_id: job.job_id).count).to eq(3)
      expect(failed_job.failed?).to be(true)
      expect(failed_job.failed_execution).to be_present

      failed_job.retry
      expect(failed_job.reload.ready?).to be(true)
    end
  ensure
    travel_back
    process&.deregister
  end

  it 'queues its notification email through Sidekiq' do
    Sidekiq::Queues.clear_all
    original_adapter = ActiveJob::Base.queue_adapter
    notification_job = Notify::EmailJob
    ActiveJob::Base.descendants.each(&:disable_test_adapter)
    ActiveJob::Base.queue_adapter = :sidekiq

    expect(notification_job.queue_adapter).to be_a(ActiveJob::QueueAdapters::SidekiqAdapter)

    Sidekiq::Testing.fake! do
      described_class.perform_now({ registration_uuid: uuid, host: host })
    end

    sidekiq_jobs = Sidekiq::Queues.jobs_by_queue.values.flatten
    expect(sidekiq_jobs.size).to eq(1)
    expect(sidekiq_jobs.first.dig('args', 0, 'job_class')).to eq('Notify::EmailJob')
  ensure
    ActiveJob::Base.queue_adapter = original_adapter
    Sidekiq::Queues.clear_all
  end

  describe '#perform' do
    before do
      perform_enqueued_jobs do
        described_class.perform_now(*arguments)
      end
    end

    context 'with legacy positional arguments' do
      let(:arguments) { [uuid, host] }

      it 'delivers the email' do
        expect(NotifyService.instance).to have_received(:send_email).with \
          template_id: template_id,
          email_address: registration_session.email,
          personalisation: {
            school_name: registration_session.school_name,
            confirmation_link: 'https://www.example.com/candidates/confirm/some-uuid'
          }
      end
    end

    context 'with named arguments' do
      let(:arguments) { [{ registration_uuid: uuid, host: host }] }

      it 'delivers the email' do
        expect(NotifyService.instance).to have_received(:send_email).with \
          template_id: template_id,
          email_address: registration_session.email,
          personalisation: {
            school_name: registration_session.school_name,
            confirmation_link: 'https://www.example.com/candidates/confirm/some-uuid'
          }
      end
    end
  end
end
