module Sql
  class StarExpander
    def initialize(sql:, database:)
      @sql = sql
      @database = database
      @browser = Glue::CatalogBrowser.new
    end

    def expand
      parser = Parser.new(@sql)
      return { sql: @sql, expanded: false } unless parser.has_select_star?

      tables = parser.from_tables
      return { sql: @sql, expanded: false } if tables.empty?

      expanded_sql = @sql.dup

      tables.each do |t|
        db = t[:database] || @database
        detail = @browser.table_detail(database: db, table_name: t[:table])
        next unless detail

        all_columns = detail[:partition_keys].map { |c| c[:name] } + detail[:columns].map { |c| c[:name] }
        next if all_columns.empty?

        prefix = t[:alias] || t[:table]
        column_list = all_columns.map { |c| "#{prefix}.#{c}" }.join(",\n  ")

        # Replace SELECT * or SELECT alias.*
        if t[:alias]
          expanded_sql.sub!(/SELECT\s+#{Regexp.escape(t[:alias])}\.\*/i, "SELECT\n  #{column_list}")
        else
          expanded_sql.sub!(/SELECT\s+\*/i, "SELECT\n  #{column_list}")
        end
      end

      { sql: expanded_sql, expanded: expanded_sql != @sql }
    end
  end
end
