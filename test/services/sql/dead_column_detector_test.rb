require "test_helper"

class Sql::DeadColumnDetectorTest < ActiveSupport::TestCase
  test "detects dead columns not in WHERE/GROUP BY/ORDER BY" do
    sql = "SELECT id, name, email, status FROM users WHERE status = 'active' ORDER BY name"
    dead = Sql::DeadColumnDetector.new(sql: sql).detect

    dead_names = dead.map { |d| d[:column] }
    assert_includes dead_names, "id"
    assert_includes dead_names, "email"
    refute_includes dead_names, "name"
    refute_includes dead_names, "status"
  end

  test "returns empty for SELECT *" do
    sql = "SELECT * FROM users WHERE id = 1"
    dead = Sql::DeadColumnDetector.new(sql: sql).detect
    assert_empty dead
  end

  test "returns empty when no filtering clauses" do
    sql = "SELECT id, name FROM users"
    dead = Sql::DeadColumnDetector.new(sql: sql).detect
    assert_empty dead
  end

  test "skips function calls" do
    sql = "SELECT COUNT(*), status FROM users WHERE id > 0 GROUP BY status"
    dead = Sql::DeadColumnDetector.new(sql: sql).detect
    dead_names = dead.map { |d| d[:column] }
    refute dead_names.any? { |n| n.include?("COUNT") }
  end
end
