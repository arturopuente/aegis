module Sql
  class TypeChecker
    COMPARISONS = /(\w+)\.(\w+)\s*=\s*(\d+|'[^']*')/

    def initialize(sql:, database:)
      @sql = sql
      @database = database
      @browser = Glue::CatalogBrowser.new
    end

    def check
      parser = Parser.new(@sql)
      tables = parser.from_tables
      return [] if tables.empty?

      warnings = []

      # Build column type map from Glue
      type_map = {}
      tables.each do |t|
        db = t[:database] || @database
        detail = @browser.table_detail(database: db, table_name: t[:table])
        next unless detail

        prefix = t[:alias] || t[:table]
        (detail[:columns] + detail[:partition_keys]).each do |col|
          type_map["#{prefix}.#{col[:name]}".downcase] = col[:type]
          type_map[col[:name].downcase] = col[:type]
        end
      end

      # Check for type mismatches in WHERE clauses
      @sql.scan(COMPARISONS) do |qualifier, column, value|
        full_name = "#{qualifier}.#{column}".downcase
        col_type = type_map[full_name] || type_map[column.downcase]
        next unless col_type

        is_string_type = col_type =~ /varchar|string|char/i
        is_numeric_value = value.match?(/\A\d+\z/)
        is_string_value = value.start_with?("'")

        if is_string_type && is_numeric_value
          warnings << {
            column: "#{qualifier}.#{column}",
            column_type: col_type,
            value: value,
            message: "Comparing varchar column '#{column}' with numeric literal #{value}. This may prevent partition pruning. Use '#{value}' instead."
          }
        elsif !is_string_type && is_string_value && col_type =~ /int|bigint|double|float|decimal/i
          warnings << {
            column: "#{qualifier}.#{column}",
            column_type: col_type,
            value: value,
            message: "Comparing numeric column '#{column}' (#{col_type}) with string literal. Consider using a numeric literal."
          }
        end
      end

      warnings
    end
  end
end
