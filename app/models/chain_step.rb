class ChainStep < ApplicationRecord
  belongs_to :scratch_chain
  belongs_to :query, optional: true

  validates :sql, presence: true
  validates :position, presence: true, uniqueness: { scope: :scratch_chain_id }

  scope :ordered, -> { order(position: :asc) }

  def run!(database: nil, workgroup: nil)
    db = database || scratch_chain.database || "default"
    wg = workgroup || scratch_chain.workgroup || "primary"

    # Build SQL that can reference previous steps via DuckDB
    full_sql = build_chain_sql

    q = Query.create!(sql: full_sql, database: db, workgroup: wg)
    update!(query: q, status: "running")

    runner = Athena::QueryRunner.new(q)
    runner.submit!

    Thread.new do
      runner.poll_until_complete!
      update!(status: q.reload.status)

      # Cache result for next step
      if q.succeeded?
        store = Duckdb::LocalStore.new
        data = runner.fetch_results
        store.save_result("chain_#{scratch_chain.id}_step_#{position}", data)
      end
    rescue => e
      update!(status: "failed")
      Rails.logger.error "Chain step #{id} error: #{e.message}"
    end

    q
  end

  private

  def build_chain_sql
    # For now, just return the step's SQL directly
    # DuckDB references like _step_1, _step_2 are handled by the local store
    sql
  end
end
