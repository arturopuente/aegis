require "test_helper"

class Sql::ParserTest < ActiveSupport::TestCase
  # -- select_columns --

  test "parses simple select columns" do
    p = Sql::Parser.new("SELECT id, name, email FROM users")
    assert_equal %w[id name email], p.select_columns
  end

  test "detects SELECT *" do
    p = Sql::Parser.new("SELECT * FROM users")
    assert_equal ["*"], p.select_columns
    assert p.has_select_star?
  end

  test "detects aliased SELECT *" do
    p = Sql::Parser.new("SELECT u.* FROM users u")
    assert p.has_select_star?
  end

  test "parses columns with functions" do
    p = Sql::Parser.new("SELECT id, COUNT(*) as cnt, SUM(amount) FROM orders")
    cols = p.select_columns
    assert_equal 3, cols.size
    assert_includes cols, "id"
    assert_includes cols, "COUNT(*) as cnt"
  end

  test "no select star for explicit columns" do
    p = Sql::Parser.new("SELECT id, name FROM users")
    refute p.has_select_star?
  end

  # -- from_tables --

  test "parses simple FROM table" do
    p = Sql::Parser.new("SELECT * FROM users")
    tables = p.from_tables
    assert_equal 1, tables.size
    assert_equal "users", tables[0][:table]
    assert_nil tables[0][:database]
  end

  test "parses database-qualified table" do
    p = Sql::Parser.new("SELECT * FROM mydb.users")
    tables = p.from_tables
    assert_equal "mydb", tables[0][:database]
    assert_equal "users", tables[0][:table]
  end

  test "parses table with alias" do
    p = Sql::Parser.new("SELECT * FROM users u")
    tables = p.from_tables
    assert_equal "users", tables[0][:table]
    assert_equal "u", tables[0][:alias]
  end

  test "parses JOIN tables" do
    p = Sql::Parser.new("SELECT * FROM users u JOIN orders o ON u.id = o.user_id")
    tables = p.from_tables
    assert_equal 2, tables.size
    assert_equal "users", tables[0][:table]
    assert_equal "orders", tables[1][:table]
  end

  # -- where_columns --

  test "parses WHERE columns single line" do
    p = Sql::Parser.new("SELECT * FROM users WHERE id = 5 AND status = 'active'")
    cols = p.where_columns
    assert_includes cols, "id"
    assert_includes cols, "status"
  end

  test "parses WHERE columns across multiple lines" do
    sql = <<~SQL
      SELECT DISTINCT type, COUNT(*) as cnt
      FROM default.data_table
      WHERE company_id = '1516'
        AND year = '2026'
        AND source_id = '240'
        AND month = '03'
      GROUP BY 1
      ORDER BY 2 DESC
    SQL
    p = Sql::Parser.new(sql)
    cols = p.where_columns
    assert_includes cols, "company_id"
    assert_includes cols, "year"
    assert_includes cols, "source_id"
    assert_includes cols, "month"
  end

  test "where_columns returns empty for no WHERE" do
    p = Sql::Parser.new("SELECT * FROM users")
    assert_equal [], p.where_columns
  end

  # -- partition_filters --

  test "detects filtered partition keys" do
    sql = "SELECT * FROM t WHERE year = '2026' AND month = '03'"
    p = Sql::Parser.new(sql)
    filters = p.partition_filters(%w[year month day])
    assert filters.find { |f| f[:key] == "year" }[:filtered]
    assert filters.find { |f| f[:key] == "month" }[:filtered]
    refute filters.find { |f| f[:key] == "day" }[:filtered]
  end

  test "partition filters work with multiline WHERE" do
    sql = <<~SQL
      SELECT * FROM data
      WHERE company_id = '1516'
        AND year = '2026'
        AND company_data_source_id = '240'
        AND month = '03'
      GROUP BY 1
    SQL
    p = Sql::Parser.new(sql)
    filters = p.partition_filters(%w[company_data_source_id year month])
    assert filters.all? { |f| f[:filtered] }, "Expected all partition keys to be detected as filtered"
  end

  # -- group_by / order_by --

  test "parses GROUP BY columns" do
    p = Sql::Parser.new("SELECT status, COUNT(*) FROM users WHERE id > 0 GROUP BY status")
    cols = p.group_by_columns
    assert_includes cols, "status"
  end

  test "parses ORDER BY columns" do
    p = Sql::Parser.new("SELECT * FROM users ORDER BY name, created_at")
    cols = p.order_by_columns
    assert_includes cols, "name"
    assert_includes cols, "created_at"
  end

  # -- CTEs --

  test "parses single CTE" do
    sql = "WITH active AS (SELECT * FROM users WHERE active = true) SELECT * FROM active"
    p = Sql::Parser.new(sql)
    ctes = p.ctes
    assert_equal 1, ctes.size
    assert_equal "active", ctes[0][:name]
  end

  test "parses multiple CTEs" do
    sql = <<~SQL
      WITH
        a AS (SELECT 1 as x),
        b AS (SELECT 2 as y)
      SELECT * FROM a JOIN b ON true
    SQL
    p = Sql::Parser.new(sql)
    ctes = p.ctes
    assert_equal 2, ctes.size
    assert_equal "a", ctes[0][:name]
    assert_equal "b", ctes[1][:name]
  end

  test "from_tables works with CTEs" do
    sql = "WITH cte AS (SELECT 1) SELECT * FROM cte JOIN users u ON true"
    p = Sql::Parser.new(sql)
    tables = p.from_tables
    table_names = tables.map { |t| t[:table] }
    # After stripping the CTE block, the main query has FROM cte JOIN users
    assert_includes table_names, "users"
    assert_includes table_names, "cte"
  end

  test "no CTEs returns empty" do
    p = Sql::Parser.new("SELECT * FROM users")
    assert_equal [], p.ctes
  end
end
