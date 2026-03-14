require "test_helper"

class Sql::ParameterExtractorTest < ActiveSupport::TestCase
  test "extracts selected value as parameter" do
    sql = "SELECT * FROM t WHERE status = 'active'"
    start_pos = sql.index("'active'")
    end_pos = start_pos + "'active'".length

    result = Sql::ParameterExtractor.new(sql: sql, selection_start: start_pos, selection_end: end_pos).extract

    assert_equal 1, result[:parameters].size
    assert_equal "status", result[:parameters][0][:name]
    assert_equal "active", result[:parameters][0][:default]
    assert_equal "string", result[:parameters][0][:type]
    assert_includes result[:sql], "{{status}}"
    refute_includes result[:sql], "'active'"
  end

  test "auto-extracts all literals" do
    sql = "SELECT * FROM t WHERE id = 42 AND name = 'alice'"
    result = Sql::ParameterExtractor.new(sql: sql).extract

    assert result[:parameters].size >= 2
    names = result[:parameters].map { |p| p[:name] }
    assert_includes names, "id"
    assert_includes names, "name"
  end

  test "infers date type" do
    sql = "SELECT * FROM t WHERE dt = 2026-03-13"
    result = Sql::ParameterExtractor.new(sql: sql).extract

    date_param = result[:parameters].find { |p| p[:name] == "dt" }
    assert_equal "date", date_param[:type]
  end

  test "infers integer type" do
    sql = "SELECT * FROM t WHERE count = 100"
    result = Sql::ParameterExtractor.new(sql: sql).extract

    param = result[:parameters].find { |p| p[:name] == "count" }
    assert_equal "integer", param[:type]
  end

  test "returns unchanged for empty selection" do
    sql = "SELECT 1"
    result = Sql::ParameterExtractor.new(sql: sql, selection_start: 3, selection_end: 3).extract
    assert_empty result[:parameters]
  end
end
