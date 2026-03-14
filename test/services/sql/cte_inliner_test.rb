require "test_helper"

class Sql::CteInlinerTest < ActiveSupport::TestCase
  test "inlines a CTE" do
    sql = "WITH active AS (SELECT id FROM users WHERE active = true) SELECT * FROM active"
    result = Sql::CteInliner.new(sql: sql, cte_name: "active").inline

    assert result[:inlined]
    refute_match /\bWITH\b/i, result[:sql]
    assert_match /SELECT id FROM users WHERE active = true/, result[:sql]
  end

  test "returns unchanged for nonexistent CTE" do
    sql = "WITH a AS (SELECT 1) SELECT * FROM a"
    result = Sql::CteInliner.new(sql: sql, cte_name: "nonexistent").inline

    refute result[:inlined]
    assert_equal sql, result[:sql]
  end

  test "returns unchanged for query without CTEs" do
    sql = "SELECT * FROM users"
    result = Sql::CteInliner.new(sql: sql, cte_name: "whatever").inline
    refute result[:inlined]
  end
end
