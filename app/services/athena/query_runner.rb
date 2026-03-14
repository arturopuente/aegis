module Athena
  class QueryRunner
    POLL_INTERVAL = 1 # seconds

    def initialize(query)
      @query = query
    end

    def submit!
      params = {
        query_string: @query.sql,
        work_group: @query.workgroup.presence || "primary"
      }

      database = @query.database.presence || "default"
      params[:query_execution_context] = { database: database }

      if ENV["ATHENA_OUTPUT_LOCATION"].present?
        params[:result_configuration] = { output_location: ENV["ATHENA_OUTPUT_LOCATION"] }
      end

      resp = client.start_query_execution(**params)
      @query.update!(athena_query_id: resp.query_execution_id, status: "submitted")
      @query
    end

    def poll!
      resp = client.get_query_execution(query_execution_id: @query.athena_query_id)
      execution = resp.query_execution
      status = execution.status.state.downcase

      attrs = { status: status }

      if execution.statistics
        attrs[:bytes_scanned] = execution.statistics.data_scanned_in_bytes
        attrs[:execution_time_ms] = execution.statistics.total_execution_time_in_millis
      end

      if execution.status.athena_error
        attrs[:error_message] = execution.status.athena_error.error_message
      elsif execution.status.state_change_reason
        attrs[:error_message] = execution.status.state_change_reason
      end

      if execution.statistics&.result_reuse_information
        attrs[:result_reused] = execution.statistics.result_reuse_information.reused_previous_result
      end

      if execution.result_configuration&.output_location
        attrs[:output_location] = execution.result_configuration.output_location
      end

      @query.update!(attrs)
      broadcast_status
      @query
    end

    def cancel!
      client.stop_query_execution(query_execution_id: @query.athena_query_id)
      @query.update!(status: "cancelled")
      broadcast_status
      @query
    end

    def poll_until_complete!
      loop do
        poll!
        break if @query.terminal?
        sleep POLL_INTERVAL
      end
    end

    def fetch_results
      fetch_results_via_s3
    rescue => e
      Rails.logger.warn "S3/DuckDB fetch failed for query #{@query.id} (#{e.class}: #{e.message}), falling back to GetQueryResults"
      fetch_results_via_api
    end

    private

    # -- S3 + DuckDB path (fast) ------------------------------------------

    def fetch_results_via_s3
      raise "No output_location" if @query.output_location.blank?

      uri = URI.parse(@query.output_location)
      bucket = uri.host
      key = uri.path.sub(%r{\A/}, "")

      tmpfile = Tempfile.new([ "athena-result", File.extname(key) ])
      begin
        s3_client.get_object(bucket: bucket, key: key, response_target: tmpfile.path)
        query_with_duckdb(tmpfile.path)
      ensure
        tmpfile.close
        tmpfile.unlink
      end
    end

    def query_with_duckdb(file_path)
      db = DuckDB::Database.open
      con = db.connect

      read_fn = file_path.end_with?(".parquet") ? "read_parquet" : "read_csv_auto"
      result = con.query("SELECT * FROM #{read_fn}('#{file_path}')")

      columns = result.columns.map { |col| { name: col.name, type: col.type } }
      rows = result.map { |row| row.map { |v| v&.to_s } }

      { columns: columns, rows: rows }
    ensure
      con&.close
      db&.close
    end

    # -- GetQueryResults fallback (slow, paginated) ------------------------

    def fetch_results_via_api
      all_rows = []
      columns = nil
      next_token = nil
      first_page = true

      loop do
        params = { query_execution_id: @query.athena_query_id, max_results: 1000 }
        params[:next_token] = next_token if next_token

        resp = client.get_query_results(**params)

        columns ||= resp.result_set.result_set_metadata.column_info.map do |col|
          { name: col.name, type: col.type }
        end

        rows = resp.result_set.rows.map { |row| row.data.map(&:var_char_value) }
        rows = rows[1..] if first_page # first row is headers
        first_page = false

        all_rows.concat(rows)
        next_token = resp.next_token
        break unless next_token
      end

      { columns: columns, rows: all_rows }
    end

    # -- Clients -----------------------------------------------------------

    def client
      @client ||= Aws::Athena::Client.new
    end

    def s3_client
      @s3_client ||= Aws::S3::Client.new
    end

    def broadcast_status
      QueryStatusChannel.broadcast_to(@query, {
        status: @query.status,
        bytes_scanned: @query.bytes_scanned,
        execution_time_ms: @query.execution_time_ms,
        cost_estimate: @query.cost_estimate,
        result_reused: @query.result_reused,
        error_message: @query.error_message,
        terminal: @query.terminal?
      })

      # Broadcast a targeted replace for the history entry inline
      # (can't use after_commit jobs — Solid Queue is out-of-process, async adapter is in-process only)
      Turbo::StreamsChannel.broadcast_replace_to(
        "queries",
        target: ActionView::RecordIdentifier.dom_id(@query),
        partial: "queries/query_history_entry",
        locals: { query: @query }
      )
    end
  end
end
