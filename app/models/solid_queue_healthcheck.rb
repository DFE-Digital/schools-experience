class SolidQueueHealthcheck
  PROCESS_KINDS = {
    worker: "Worker",
    dispatcher: "Dispatcher",
    scheduler: "Scheduler",
  }.freeze

  def to_h
    alive_kinds = alive_process_kinds
    checks = PROCESS_KINDS.transform_values { |kind| alive_kinds.include?(kind) }

    { checks: checks, healthy: checks.values.all?, failed_executions: SolidQueue::FailedExecution.count }
  end

private

  def alive_process_kinds
    SolidQueue::Process
      .where(kind: PROCESS_KINDS.values)
      .where(last_heartbeat_at: SolidQueue.process_alive_threshold.ago..)
      .distinct
      .pluck(:kind)
  end
end
