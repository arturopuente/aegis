module Sql
  class DeadColumnDetector
    def initialize(sql:)
      @sql = sql
    end

    def detect
      parser = Parser.new(@sql)
      select_cols = parser.select_columns
      return [] if select_cols.include?("*") || select_cols.empty?

      referenced = Set.new
      referenced.merge(parser.where_columns.map(&:downcase))
      referenced.merge(parser.group_by_columns.map(&:downcase))
      referenced.merge(parser.order_by_columns.map(&:downcase))

      # If no WHERE/GROUP BY/ORDER BY, nothing is "dead"
      return [] if referenced.empty?

      dead = []
      select_cols.each do |col_expr|
        # Extract the column name (handle aliases like "col AS alias")
        col_name = col_expr.split(/\s+AS\s+/i).first.split(".").last.strip.downcase
        # Skip function calls and complex expressions
        next if col_expr.include?("(")
        next if referenced.include?(col_name)

        dead << {
          column: col_expr.strip,
          reason: "Selected but not referenced in WHERE, GROUP BY, or ORDER BY"
        }
      end

      dead
    end
  end
end
