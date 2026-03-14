module Athena
  class CostEstimator
    COST_PER_TB = 5.0 # USD
    SCAN_THRESHOLD_BYTES = 1.gigabyte

    def initialize(sql:, database: "default")
      @sql = sql
      @database = database
      @parser = Sql::Parser.new(sql)
      @browser = Glue::CatalogBrowser.new
    end

    def analyze
      warnings = []
      warnings.concat(check_partition_filters)
      warnings.concat(check_select_star)
      warnings.concat(check_result_reuse)
      { warnings: warnings, scan_threshold: SCAN_THRESHOLD_BYTES }
    end

    private

    def check_partition_filters
      warnings = []

      @parser.from_tables.each do |t|
        db = t[:database] || @database
        detail = @browser.table_detail(database: db, table_name: t[:table])
        next unless detail
        next if detail[:partition_keys].empty?

        pk_names = detail[:partition_keys].map { |pk| pk[:name] }
        filters = @parser.partition_filters(pk_names)

        unfiltered = filters.reject { |f| f[:filtered] }
        next if unfiltered.empty?

        warnings << {
          type: "partition_filter",
          severity: "high",
          table: "#{db}.#{t[:table]}",
          message: "No filter on partition key#{unfiltered.size > 1 ? 's' : ''}: #{unfiltered.map { |f| f[:key] }.join(', ')}. This will scan all partitions.",
          suggestion: "Add WHERE #{unfiltered.first[:key]} = '...' to reduce scan cost."
        }
      end

      warnings
    end

    def check_select_star
      warnings = []

      if @parser.has_select_star?
        @parser.from_tables.each do |t|
          db = t[:database] || @database
          detail = @browser.table_detail(database: db, table_name: t[:table])
          next unless detail

          format = detail[:storage_format] || (detail[:columns].any? ? nil : "unknown")
          if format.in?(%w[Parquet ORC])
            col_count = detail[:columns].size
            warnings << {
              type: "select_star",
              severity: "medium",
              table: "#{db}.#{t[:table]}",
              message: "SELECT * on #{format} table with #{col_count} columns. Column selection could significantly reduce scan.",
              suggestion: "Use Expand SELECT * (right-click menu) to select specific columns."
            }
          end
        end
      end

      warnings
    end

    def check_result_reuse
      warnings = []

      # Check if this exact query was recently run
      normalized = @sql.strip.gsub(/\s+/, " ").downcase
      recent = Query.where(status: "succeeded")
                    .where("created_at > ?", 24.hours.ago)
                    .order(created_at: :desc)
                    .limit(100)

      match = recent.find { |q| q.sql.strip.gsub(/\s+/, " ").downcase == normalized }
      if match
        warnings << {
          type: "result_reuse",
          severity: "info",
          message: "Identical query was run #{time_ago(match.created_at)}. Athena may reuse cached results.",
          query_id: match.id,
          bytes_scanned: match.bytes_scanned,
          result_reused: match.result_reused
        }
      end

      warnings
    end

    def time_ago(time)
      diff = Time.current - time
      if diff < 60
        "#{diff.to_i}s ago"
      elsif diff < 3600
        "#{(diff / 60).to_i}m ago"
      else
        "#{(diff / 3600).to_i}h ago"
      end
    end
  end
end
