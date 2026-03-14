module Athena
  class QueryExplainer
    def initialize(database: "default", workgroup: "primary")
      @database = database
      @workgroup = workgroup
    end

    def explain(sql)
      explain_sql = "EXPLAIN #{sql}"

      query = Query.create!(
        sql: explain_sql,
        database: @database,
        workgroup: @workgroup,
        status: "submitted"
      )

      runner = QueryRunner.new(query)
      runner.submit!
      runner.poll_until_complete!

      if query.succeeded?
        results = runner.fetch_results
        plan_text = results[:rows].map { |r| r.join(" ") }.join("\n")
        query.update!(explain_plan: plan_text)
        { plan: plan_text, query_id: query.id, bytes_scanned: query.bytes_scanned }
      else
        { error: query.error_message, query_id: query.id }
      end
    rescue => e
      { error: e.message }
    end

    def explain_analyze(sql)
      explain_sql = "EXPLAIN ANALYZE #{sql}"

      query = Query.create!(
        sql: explain_sql,
        database: @database,
        workgroup: @workgroup,
        status: "submitted"
      )

      runner = QueryRunner.new(query)
      runner.submit!
      runner.poll_until_complete!

      if query.succeeded?
        results = runner.fetch_results
        plan_text = results[:rows].map { |r| r.join(" ") }.join("\n")
        { plan: plan_text, query_id: query.id, bytes_scanned: query.bytes_scanned }
      else
        { error: query.error_message, query_id: query.id }
      end
    rescue => e
      { error: e.message }
    end
  end
end
