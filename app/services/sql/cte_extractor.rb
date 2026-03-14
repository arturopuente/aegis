module Sql
  class CteExtractor
    def initialize(sql:, selection_start:, selection_end:)
      @sql = sql
      @start = selection_start.to_i
      @end = selection_end.to_i
    end

    def extract
      return { sql: @sql, extracted: false } if @start >= @end || @end > @sql.length

      subquery = @sql[@start...@end].strip
      return { sql: @sql, extracted: false } if subquery.empty?

      cte_name = generate_cte_name

      # Replace the selected subquery with the CTE name
      new_sql = @sql.dup
      new_sql[@start...@end] = cte_name

      # Add CTE to the top
      parser = Parser.new(@sql)
      existing_ctes = parser.ctes

      if existing_ctes.any?
        # Add after existing CTEs
        new_sql = new_sql.sub(/(WITH\s+)/i, "\\1#{cte_name} AS (\n  #{subquery}\n),\n")
      else
        new_sql = "WITH #{cte_name} AS (\n  #{subquery}\n)\n#{new_sql}"
      end

      { sql: new_sql, extracted: true, cte_name: cte_name }
    end

    private

    def generate_cte_name
      parser = Parser.new(@sql)
      existing = parser.ctes.map { |c| c[:name] }
      n = 1
      n += 1 while existing.include?("cte_#{n}")
      "cte_#{n}"
    end
  end
end
