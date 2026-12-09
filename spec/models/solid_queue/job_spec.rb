require "rails_helper"

RSpec.describe SolidQueue::Job do
  it "persists queue records without affecting application database queries" do
    job = described_class.create!(
      queue_name: "default",
      class_name: "ExampleJob",
      arguments: {}
    )

    expect(described_class.find(job.id).arguments).to eq({})
    expect(ApplicationRecord.connection.select_value("SELECT 1").to_i).to eq(1)
  end
end
