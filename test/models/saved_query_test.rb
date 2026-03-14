require "test_helper"

class SavedQueryTest < ActiveSupport::TestCase
  test "requires name and sql" do
    sq = SavedQuery.new
    refute sq.valid?
    assert_includes sq.errors[:name], "can't be blank"
    assert_includes sq.errors[:sql], "can't be blank"
  end

  test "name must be unique" do
    SavedQuery.create!(name: "my_query", sql: "SELECT 1")
    sq = SavedQuery.new(name: "my_query", sql: "SELECT 2")
    refute sq.valid?
    assert_includes sq.errors[:name], "has already been taken"
  end

  test "parameterized? with parameters" do
    sq = SavedQuery.new(name: "q", sql: "SELECT 1", parameters: [{ "name" => "x" }])
    assert sq.parameterized?
  end

  test "parameterized? without parameters" do
    sq = SavedQuery.new(name: "q", sql: "SELECT 1", parameters: [])
    refute sq.parameterized?
  end

  test "parameterized? with nil" do
    sq = SavedQuery.new(name: "q", sql: "SELECT 1", parameters: nil)
    refute sq.parameterized?
  end

  test "render_sql substitutes parameters" do
    sq = SavedQuery.new(
      name: "q",
      sql: "SELECT * FROM t WHERE status = '{{status}}' AND year = '{{year}}'",
      parameters: [
        { "name" => "status", "default" => "active" },
        { "name" => "year", "default" => "2026" }
      ]
    )

    result = sq.render_sql("status" => "inactive", "year" => "2025")
    assert_equal "SELECT * FROM t WHERE status = 'inactive' AND year = '2025'", result
  end

  test "render_sql uses defaults when values not provided" do
    sq = SavedQuery.new(
      name: "q",
      sql: "SELECT * FROM t WHERE id = {{id}}",
      parameters: [{ "name" => "id", "default" => "42" }]
    )

    result = sq.render_sql({})
    assert_equal "SELECT * FROM t WHERE id = 42", result
  end

  test "parameter_definitions returns structured list" do
    sq = SavedQuery.new(
      name: "q", sql: "SELECT 1",
      parameters: [
        { "name" => "dt", "type" => "date", "default" => "2026-01-01" },
        { "name" => "count", "type" => "integer", "default" => "10" }
      ]
    )

    defs = sq.parameter_definitions
    assert_equal 2, defs.size
    assert_equal "dt", defs[0][:name]
    assert_equal "date", defs[0][:type]
    assert_equal "count", defs[1][:name]
  end
end
