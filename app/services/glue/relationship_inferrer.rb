module Glue
  class RelationshipInferrer
    ID_PATTERNS = %w[_id _key _fk _ref].freeze

    def initialize(database:)
      @database = database
      @browser = CatalogBrowser.new
    end

    def infer_for(table_name:, columns:)
      all_tables = @browser.tables(database: @database)
      relationships = []

      id_columns = columns.select { |c| ID_PATTERNS.any? { |p| c[:name].end_with?(p) } }

      id_columns.each do |col|
        # e.g., user_id -> users table, order_id -> orders table
        base = col[:name].sub(/(_id|_key|_fk|_ref)$/, "")
        candidates = all_tables.select { |t| t[:name] != table_name }

        candidates.each do |t|
          # Match by table name (singular/plural)
          if t[:name] == base || t[:name] == "#{base}s" || t[:name] == base.sub(/s$/, "")
            relationships << {
              source_column: col[:name],
              target_table: t[:name],
              target_column: "id",
              confidence: :high,
              reason: "column name pattern"
            }
          end
        end
      end

      # Also check query history for JOIN patterns
      join_rels = infer_from_query_history(table_name)
      relationships.concat(join_rels)

      relationships.uniq { |r| [r[:source_column], r[:target_table]] }
    end

    private

    def infer_from_query_history(table_name)
      queries = Query.where("sql LIKE ? AND sql LIKE ?", "%#{table_name}%", "%JOIN%")
                     .where(status: "succeeded")
                     .order(created_at: :desc)
                     .limit(50)

      relationships = []

      queries.each do |q|
        # Extract JOIN ... ON patterns
        q.sql.scan(/JOIN\s+(?:\w+\.)?(\w+)\s+\w*\s*ON\s+\w+\.(\w+)\s*=\s*\w+\.(\w+)/i) do |joined_table, col_a, col_b|
          next if joined_table == table_name
          relationships << {
            source_column: col_a,
            target_table: joined_table,
            target_column: col_b,
            confidence: :medium,
            reason: "query history"
          }
        end
      end

      relationships.uniq { |r| [r[:source_column], r[:target_table]] }
    end
  end
end
