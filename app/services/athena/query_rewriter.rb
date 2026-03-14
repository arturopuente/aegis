module Athena
  class QueryRewriter
    def initialize(sql:, database: "default", workgroup: "primary")
      @sql = sql
      @database = database
      @workgroup = workgroup
    end

    def suggest_rewrites
      rewrites = []
      rewrites.concat(try_star_expansion)
      rewrites.concat(try_predicate_pushdown)
      rewrites.compact
    end

    def compare_with_explain(rewrites)
      explainer = QueryExplainer.new(database: @database, workgroup: @workgroup)

      original_plan = explainer.explain(@sql)

      rewrites.map do |rewrite|
        plan = explainer.explain(rewrite[:sql])
        rewrite.merge(
          plan: plan[:plan],
          estimated_bytes: plan[:bytes_scanned],
          original_bytes: original_plan[:bytes_scanned],
          savings_pct: calculate_savings(original_plan[:bytes_scanned], plan[:bytes_scanned])
        )
      end
    end

    private

    def try_star_expansion
      result = Sql::StarExpander.new(sql: @sql, database: @database).expand
      return [] unless result[:expanded]

      [{
        strategy: "select_star_expansion",
        label: "Expand SELECT * to explicit columns",
        sql: result[:sql],
        reason: "Columnar formats (Parquet/ORC) only read requested columns"
      }]
    end

    def try_predicate_pushdown
      parser = Sql::Parser.new(@sql)
      ctes = parser.ctes
      return [] if ctes.empty?

      # Check if WHERE conditions could be pushed into CTEs
      where_cols = parser.where_columns
      return [] if where_cols.empty?

      # Simple heuristic: if the main query filters on a column that's selected in a CTE,
      # suggest moving that filter into the CTE
      suggestions = []

      ctes.each do |cte|
        cte_parser = Sql::Parser.new("SELECT * FROM (#{cte[:full_text].sub(/\A\w+\s+AS\s*\(\s*/i, '').sub(/\s*\)\s*\z/i, '')})")
        cte_select_cols = cte_parser.select_columns.map { |c| c.split(".").last.split(/\s+AS\s+/i).last.strip.downcase }

        pushable = where_cols.select { |w| cte_select_cols.include?(w.downcase) }
        next if pushable.empty?

        suggestions << {
          strategy: "predicate_pushdown",
          label: "Push filter into CTE '#{cte[:name]}'",
          sql: @sql, # Would need actual rewrite logic
          reason: "Filtering earlier reduces intermediate data"
        }
      end

      suggestions
    end

    def calculate_savings(original, rewritten)
      return nil if original.nil? || rewritten.nil? || original == 0
      ((original - rewritten).to_f / original * 100).round(1)
    end
  end
end
