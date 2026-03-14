module Athena
  class SessionBrowser
    def initialize(workgroup: "primary")
      @workgroup = workgroup
    end

    def running_queries
      results = []
      next_token = nil

      loop do
        params = {
          work_group: @workgroup,
          state_filter: "RUNNING"
        }
        params[:next_token] = next_token if next_token

        resp = client.list_query_executions(**params)
        break if resp.query_execution_ids.empty?

        # Fetch details in batches
        resp.query_execution_ids.each_slice(50) do |ids|
          detail_resp = client.batch_get_query_execution(query_execution_ids: ids)
          detail_resp.query_executions.each do |exec|
            results << {
              query_execution_id: exec.query_execution_id,
              query: exec.query.truncate(200),
              state: exec.status.state,
              submitted_at: exec.status.submission_date_time,
              database: exec.query_execution_context&.database,
              bytes_scanned: exec.statistics&.data_scanned_in_bytes,
              execution_time_ms: exec.statistics&.total_execution_time_in_millis
            }
          end
        end

        next_token = resp.next_token
        break unless next_token
        break if results.size >= 200
      end

      results.sort_by { |r| r[:submitted_at] || Time.at(0) }.reverse
    end

    def kill_query(query_execution_id)
      client.stop_query_execution(query_execution_id: query_execution_id)
      { killed: true, query_execution_id: query_execution_id }
    end

    def query_timeline(query_execution_id)
      resp = client.get_query_execution(query_execution_id: query_execution_id)
      exec = resp.query_execution

      timeline = []
      if exec.status.submission_date_time
        timeline << { phase: "submitted", time: exec.status.submission_date_time }
      end
      if exec.statistics&.query_queue_time_in_millis
        queue_end = exec.status.submission_date_time + (exec.statistics.query_queue_time_in_millis / 1000.0)
        timeline << { phase: "queued", duration_ms: exec.statistics.query_queue_time_in_millis, end_time: queue_end }
      end
      if exec.statistics&.query_planning_time_in_millis
        timeline << { phase: "planning", duration_ms: exec.statistics.query_planning_time_in_millis }
      end
      if exec.statistics&.total_execution_time_in_millis
        timeline << { phase: "executing", duration_ms: exec.statistics.total_execution_time_in_millis }
      end
      if exec.status.completion_date_time
        timeline << { phase: "completed", time: exec.status.completion_date_time, state: exec.status.state }
      end

      {
        query_execution_id: query_execution_id,
        query: exec.query,
        state: exec.status.state,
        timeline: timeline,
        bytes_scanned: exec.statistics&.data_scanned_in_bytes
      }
    end

    private

    def client
      @client ||= Aws::Athena::Client.new
    end
  end
end
