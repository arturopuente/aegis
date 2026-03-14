require "test_helper"

class PinnedTableTest < ActiveSupport::TestCase
  test "requires database and table_name" do
    pt = PinnedTable.new
    refute pt.valid?
    assert_includes pt.errors[:database], "can't be blank"
    assert_includes pt.errors[:table_name], "can't be blank"
  end

  test "full_name combines database and table" do
    pt = PinnedTable.new(database: "mydb", table_name: "events")
    assert_equal "mydb.events", pt.full_name
  end

  test "uniqueness on database + table_name" do
    PinnedTable.create!(database: "db", table_name: "t")
    dupe = PinnedTable.new(database: "db", table_name: "t")
    refute dupe.valid?
  end
end
