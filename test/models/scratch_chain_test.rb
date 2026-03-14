require "test_helper"

class ScratchChainTest < ActiveSupport::TestCase
  test "display_name uses name when present" do
    chain = ScratchChain.create!(name: "My Analysis")
    assert_equal "My Analysis", chain.display_name
  end

  test "display_name falls back to id" do
    chain = ScratchChain.create!
    assert_equal "Chain ##{chain.id}", chain.display_name
  end

  test "fork_at copies steps up to position" do
    chain = ScratchChain.create!(name: "Original", database: "mydb")
    chain.chain_steps.create!(position: 1, sql: "SELECT 1")
    chain.chain_steps.create!(position: 2, sql: "SELECT 2")
    chain.chain_steps.create!(position: 3, sql: "SELECT 3")

    forked = chain.fork_at(2)

    assert_equal chain.id, forked.parent_chain_id
    assert_equal 2, forked.fork_position
    assert_equal "mydb", forked.database
    assert_equal 2, forked.chain_steps.count
    assert_equal "SELECT 1", forked.chain_steps.ordered.first.sql
    assert_equal "SELECT 2", forked.chain_steps.ordered.last.sql
  end

  test "fork creates named chain" do
    chain = ScratchChain.create!(name: "Test")
    chain.chain_steps.create!(position: 1, sql: "SELECT 1")

    forked = chain.fork_at(1)
    assert_match /fork at 1/, forked.name
  end

  test "destroying chain destroys steps" do
    chain = ScratchChain.create!
    chain.chain_steps.create!(position: 1, sql: "SELECT 1")
    chain.chain_steps.create!(position: 2, sql: "SELECT 2")

    assert_difference "ChainStep.count", -2 do
      chain.destroy
    end
  end
end
