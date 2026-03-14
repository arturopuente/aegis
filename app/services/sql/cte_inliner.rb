module Sql
  class CteInliner
    def initialize(sql:, cte_name:)
      @sql = sql
      @cte_name = cte_name
    end

    def inline
      parser = Parser.new(@sql)
      cte = parser.ctes.find { |c| c[:name] == @cte_name }
      return { sql: @sql, inlined: false } unless cte

      # Extract the CTE body (inside parentheses)
      body = cte[:full_text].sub(/\A\w+\s+AS\s*\(\s*/im, "").sub(/\s*\)\s*\z/im, "")

      new_sql = @sql.dup

      # Remove the CTE definition
      new_sql.sub!(/#{Regexp.escape(@cte_name)}\s+AS\s*\((?:[^()]*|\((?:[^()]*|\([^()]*\))*\))*\)\s*,?\s*/im, "")

      # Clean up WITH if no CTEs remain
      new_parser = Parser.new(new_sql)
      if new_parser.ctes.empty?
        new_sql.sub!(/\AWITH\s*/im, "")
      end

      # Replace references to the CTE name with inline subquery
      new_sql.gsub!(/\b#{Regexp.escape(@cte_name)}\b/, "(#{body})")

      { sql: new_sql.strip, inlined: true }
    end
  end
end
