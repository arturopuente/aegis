require "test_helper"

class Sql::CteExtractorTest < ActiveSupport::TestCase
  test "extracts subquery into CTE" do
    sql = "SELECT * FROM (SELECT id FROM users WHERE active = true) sub"
    # Select the subquery body
    start_pos = sql.index("SELECT id")
    end_pos = sql.index(") sub")
    result = Sql::CteExtractor.new(sql: sql, selection_start: start_pos, selection_end: end_pos).extract

    assert result[:extracted]
    assert_equal "cte_1", result[:cte_name]
    assert_match /WITH cte_1 AS/, result[:sql]
  end

  test "generates sequential CTE names" do
    sql = "WITH cte_1 AS (SELECT 1) SELECT * FROM (SELECT 2) sub"
    start_pos = sql.index("SELECT 2")
    end_pos = sql.index(") sub")
    result = Sql::CteExtractor.new(sql: sql, selection_start: start_pos, selection_end: end_pos).extract

    assert result[:extracted]
    assert_equal "cte_2", result[:cte_name]
  end

  test "returns unchanged for empty selection" do
    sql = "SELECT * FROM users"
    result = Sql::CteExtractor.new(sql: sql, selection_start: 5, selection_end: 5).extract
    refute result[:extracted]
    assert_equal sql, result[:sql]
  end

  test "returns unchanged for out-of-bounds selection" do
    sql = "SELECT 1"
    result = Sql::CteExtractor.new(sql: sql, selection_start: 0, selection_end: 100).extract
    refute result[:extracted]
  end
end
