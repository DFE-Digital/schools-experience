require "rails_helper"

RSpec.describe SolidQueueHealthcheck do
  let(:process_kinds) { %w[Worker Dispatcher Scheduler] }
  let(:processes) do
    process_kinds.map do |kind|
      SolidQueue::Process.register(
        kind: kind,
        pid: Process.pid,
        hostname: "rspec",
        name: "solid-queue-healthcheck-#{kind}-#{SecureRandom.hex(4)}"
      )
    end
  end

  before { processes }

  after do
    processes.each(&:deregister)
  end

  it "reports each recent process as healthy" do
    expect(described_class.new.to_h).to eq(
      checks: { worker: true, dispatcher: true, scheduler: true },
      healthy: true
    )
  end

  context "when the Scheduler heartbeat is stale" do
    before do
      scheduler = processes.find { |process| process.kind == "Scheduler" }
      scheduler.update!(last_heartbeat_at: SolidQueue.process_alive_threshold.ago - 1.second)
    end

    it "reports the Scheduler and overall check as unhealthy" do
      expect(described_class.new.to_h).to eq(
        checks: { worker: true, dispatcher: true, scheduler: false },
        healthy: false
      )
    end
  end

  context "when the Scheduler is missing" do
    let(:process_kinds) { %w[Worker Dispatcher] }

    it "reports the missing Scheduler and overall check as unhealthy" do
      expect(described_class.new.to_h).to eq(
        checks: { worker: true, dispatcher: true, scheduler: false },
        healthy: false
      )
    end
  end
end
