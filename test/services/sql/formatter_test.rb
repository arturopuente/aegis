require "test_helper"

class Sql::FormatterTest < ActiveSupport::TestCase
  test "formats simple SELECT" do
    sql = "SELECT id, name, email FROM users WHERE active = true ORDER BY name"
    result = Sql::Formatter.new(sql).format

    assert_match /^SELECT$/m, result
    assert_match /^\s+id,$/m, result
    assert_match /^FROM/m, result
    assert_match /^WHERE/m, result
    assert_match /^ORDER BY/m, result
  end

  test "formats SELECT * without splitting columns" do
    sql = "SELECT * FROM users WHERE id = 1"
    result = Sql::Formatter.new(sql).format

    assert_includes result, "SELECT *"
    assert_match /^FROM/m, result
    assert_match /^WHERE/m, result
  end

  test "puts AND on indented lines" do
    sql = "SELECT * FROM t WHERE a = 1 AND b = 2 AND c = 3"
    result = Sql::Formatter.new(sql).format

    lines = result.lines.map(&:rstrip)
    and_lines = lines.select { |l| l.strip.start_with?("AND") }
    assert and_lines.all? { |l| l.start_with?("  ") }, "AND should be indented"
    assert_equal 2, and_lines.size
  end

  test "handles JOIN" do
    sql = "SELECT a.id, b.name FROM users a JOIN orders b ON a.id = b.user_id WHERE a.active = true"
    result = Sql::Formatter.new(sql).format

    assert_match /^JOIN/m, result
    assert_match /^FROM/m, result
  end

  test "normalizes whitespace" do
    sql = "SELECT   id,\n\n   name   FROM   users   WHERE   id  =  1"
    result = Sql::Formatter.new(sql).format

    # No double spaces in content (ignoring leading indent)
    content_without_indent = result.gsub(/^\s+/, "")
    refute_match(/  /, content_without_indent)
  end

  test "formats GROUP BY and HAVING" do
    sql = "SELECT status, COUNT(*) FROM users WHERE active = true GROUP BY status HAVING COUNT(*) > 5"
    result = Sql::Formatter.new(sql).format

    assert_match /^GROUP BY/m, result
    assert_match /^HAVING/m, result
  end

  test "handles empty input" do
    result = Sql::Formatter.new("").format
    assert_equal "", result
  end

  test "handles single keyword" do
    result = Sql::Formatter.new("SELECT 1").format
    assert_includes result, "SELECT 1"
  end
end
