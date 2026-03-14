require "test_helper"

class Athena::PlanParserTest < ActiveSupport::TestCase
  test "parses simple plan tree" do
    plan = <<~PLAN
      Output[name, email]
        TableScan[users, columns: name, email]
    PLAN

    root = Athena::PlanParser.new(plan).parse

    assert_not_nil root
    assert_equal "Output", root.type
    assert_equal ["name", "email"], root.columns
    assert_equal 1, root.children.size
    assert_equal "TableScan", root.children[0].type
  end

  test "parses nested plan with multiple levels" do
    plan = <<~PLAN
      Output[col1, col2]
        TopN[100]
          InnerJoin[id = user_id] est. 5000 rows
            TableScan[users]
            TableScan[orders]
    PLAN

    root = Athena::PlanParser.new(plan).parse

    assert_equal "Output", root.type
    top_n = root.children[0]
    assert_equal "TopN", top_n.type
    join = top_n.children[0]
    assert_equal "InnerJoin", join.type
    assert_equal 5000, join.estimated_rows
    assert_equal 2, join.children.size
    assert_equal "TableScan", join.children[0].type
    assert_equal "TableScan", join.children[1].type
  end

  test "extracts estimated rows" do
    plan = "Filter[expr] est. 1,000,000 rows"
    root = Athena::PlanParser.new(plan).parse

    assert_equal 1_000_000, root.estimated_rows
  end

  test "extracts rows with colon syntax" do
    plan = "Aggregate[GROUP BY] rows: 500"
    root = Athena::PlanParser.new(plan).parse

    assert_equal 500, root.estimated_rows
  end

  test "extracts detail from brackets" do
    plan = "InnerJoin[a.id = b.user_id]"
    root = Athena::PlanParser.new(plan).parse

    assert_equal "InnerJoin", root.type
    assert_equal "a.id = b.user_id", root.detail
  end

  test "returns nil for blank input" do
    assert_nil Athena::PlanParser.new("").parse
    assert_nil Athena::PlanParser.new(nil).parse
  end

  test "skips Query Plan header" do
    plan = <<~PLAN
      Query Plan
      Output[x]
        TableScan[t]
    PLAN

    root = Athena::PlanParser.new(plan).parse
    assert_equal "Output", root.type
  end

  test "each node gets a unique id" do
    plan = <<~PLAN
      Output[x]
        TableScan[a]
        TableScan[b]
    PLAN

    root = Athena::PlanParser.new(plan).parse
    ids = [root.id, root.children[0].id, root.children[1].id]
    assert_equal ids.uniq.size, ids.size
  end
end
