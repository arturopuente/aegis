require "test_helper"

class Athena::PlanComparatorTest < ActiveSupport::TestCase
  test "identical plans are structurally equal" do
    plan_text = <<~PLAN
      Output[x]
        TableScan[users]
    PLAN

    a = Athena::PlanParser.new(plan_text).parse
    b = Athena::PlanParser.new(plan_text).parse
    diff = Athena::PlanComparator.new(a, b).compare

    assert diff[:structural_match]
    assert_equal diff[:nodes_a], diff[:nodes_b]
  end

  test "different node types detected" do
    a = Athena::PlanParser.new("Output[x]\n  TableScan[t]").parse
    b = Athena::PlanParser.new("Output[x]\n  Filter[expr]").parse
    diff = Athena::PlanComparator.new(a, b).compare

    refute diff[:structural_match]
    changed = diff[:differences].find { |d| d[:type] == "changed" }
    assert_not_nil changed
    assert_equal "TableScan", changed[:from]
    assert_equal "Filter", changed[:to]
  end

  test "detects added nodes" do
    a = Athena::PlanParser.new("Output[x]").parse
    b_text = "Output[x]\n  TableScan[t]"
    b = Athena::PlanParser.new(b_text).parse
    diff = Athena::PlanComparator.new(a, b).compare

    added = diff[:differences].find { |d| d[:type] == "added" }
    assert_not_nil added
  end

  test "detects removed nodes" do
    a_text = "Output[x]\n  TableScan[t]"
    a = Athena::PlanParser.new(a_text).parse
    b = Athena::PlanParser.new("Output[x]").parse
    diff = Athena::PlanComparator.new(a, b).compare

    removed = diff[:differences].find { |d| d[:type] == "removed" }
    assert_not_nil removed
  end

  test "detects row count changes" do
    a = Athena::PlanParser.new("Filter[x] est. 100 rows").parse
    b = Athena::PlanParser.new("Filter[x] est. 500 rows").parse
    diff = Athena::PlanComparator.new(a, b).compare

    rows_changed = diff[:differences].find { |d| d[:type] == "rows_changed" }
    assert_not_nil rows_changed
    assert_equal 100, rows_changed[:from]
    assert_equal 500, rows_changed[:to]
  end

  test "returns error when plans are nil" do
    diff = Athena::PlanComparator.new(nil, nil).compare
    assert diff[:error]
  end
end
