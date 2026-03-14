module Glue
  class TableHealth
    def initialize(database:)
      @database = database
      @browser = CatalogBrowser.new
    end

    def check_all
      tables = @browser.tables(database: @database)
      issues = []

      tables.each do |table|
        detail = @browser.table_detail(database: @database, table_name: table[:name])
        next unless detail

        issues.concat(check_table(detail))
      end

      issues
    end

    private

    def check_table(detail)
      issues = []
      full_name = "#{detail[:database]}.#{detail[:name]}"

      # Stale table (not updated in 7+ days)
      if detail[:update_time] && detail[:update_time] < 7.days.ago
        staleness = ((Time.current - detail[:update_time]) / 1.day).round
        issues << {
          table: full_name,
          type: "stale",
          severity: staleness > 30 ? "high" : "medium",
          message: "Table not updated in #{staleness} days",
          detail: "Last updated: #{detail[:update_time].strftime('%Y-%m-%d')}"
        }
      end

      # Expensive format
      format = detail[:storage_format]
      if format.in?(%w[CSV JSON])
        issues << {
          table: full_name,
          type: "format",
          severity: "medium",
          message: "Using #{format} format (expensive to scan)",
          detail: "Consider converting to Parquet or ORC for column pruning"
        }
      end

      # Partitioned but no projection
      if detail[:partition_keys].any? && !detail[:partition_projection]
        parts = @browser.partitions(database: detail[:database], table_name: detail[:name])
        if parts.size >= 10_000
          issues << {
            table: full_name,
            type: "partition_count",
            severity: "high",
            message: "#{parts.size}+ partitions without projection",
            detail: "Enable partition projection to avoid slow GetPartitions calls"
          }
        end
      end

      issues
    end
  end
end
