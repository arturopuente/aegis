require "test_helper"

class QueryTest < ActiveSupport::TestCase
  test "requires sql" do
    q = Query.new(sql: nil)
    refute q.valid?
    assert_includes q.errors[:sql], "can't be blank"
  end

  test "validates status inclusion" do
    q = Query.new(sql: "SELECT 1", status: "bogus")
    refute q.valid?
  end

  test "allows valid statuses" do
    %w[submitted queued running succeeded failed cancelled].each do |s|
      q = Query.new(sql: "SELECT 1", status: s)
      assert q.valid?, "Expected status '#{s}' to be valid"
    end
  end

  test "terminal? for terminal states" do
    assert Query.new(status: "succeeded").terminal?
    assert Query.new(status: "failed").terminal?
    assert Query.new(status: "cancelled").terminal?
  end

  test "terminal? false for non-terminal states" do
    refute Query.new(status: "submitted").terminal?
    refute Query.new(status: "queued").terminal?
    refute Query.new(status: "running").terminal?
  end

  test "succeeded?" do
    assert Query.new(status: "succeeded").succeeded?
    refute Query.new(status: "failed").succeeded?
  end

  test "cost_estimate calculation" do
    q = Query.new(bytes_scanned: 1.terabyte)
    assert_equal 5.0, q.cost_estimate
  end

  test "cost_estimate for small scan" do
    q = Query.new(bytes_scanned: 100.megabytes)
    expected = (100.megabytes.to_f / 1.terabyte * 5).round(4)
    assert_equal expected, q.cost_estimate
  end

  test "cost_estimate nil when no bytes" do
    assert_nil Query.new(bytes_scanned: nil).cost_estimate
  end

  test "recent scope orders by created_at desc" do
    old = Query.create!(sql: "SELECT 1", created_at: 2.hours.ago)
    new_q = Query.create!(sql: "SELECT 2", created_at: 1.minute.ago)

    assert_equal new_q, Query.recent.first
  end

  test "running scope filters active queries" do
    Query.create!(sql: "SELECT 1", status: "running")
    Query.create!(sql: "SELECT 2", status: "succeeded")
    Query.create!(sql: "SELECT 3", status: "submitted")

    running = Query.running
    assert_equal 2, running.count
    assert running.all? { |q| %w[submitted queued running].include?(q.status) }
  end
end
