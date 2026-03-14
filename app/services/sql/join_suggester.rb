module Sql
  class JoinSuggester
    def initialize(sql:, database:)
      @sql = sql
      @database = database
    end

    def suggest
      parser = Parser.new(@sql)
      tables = parser.from_tables
      return [] if tables.empty?

      browser = Glue::CatalogBrowser.new
      inferrer = Glue::RelationshipInferrer.new(database: @database)

      suggestions = []

      tables.each do |t|
        db = t[:database] || @database
        detail = browser.table_detail(database: db, table_name: t[:table])
        next unless detail

        rels = inferrer.infer_for(table_name: t[:table], columns: detail[:columns])

        rels.each do |rel|
          # Skip if already joined
          already_joined = tables.any? { |jt| jt[:table] == rel[:target_table] }
          next if already_joined

          alias_name = t[:alias] || t[:table]
          suggestions << {
            source_table: t[:table],
            target_table: rel[:target_table],
            join_clause: "JOIN #{db}.#{rel[:target_table]} ON #{alias_name}.#{rel[:source_column]} = #{rel[:target_table]}.#{rel[:target_column]}",
            confidence: rel[:confidence],
            reason: rel[:reason]
          }
        end
      end

      suggestions.uniq { |s| s[:target_table] }
    end
  end
end
