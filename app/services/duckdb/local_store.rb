module Duckdb
  class LocalStore
    STORE_DIR = Rails.root.join("tmp", "duckdb_cache")

    def initialize
      FileUtils.mkdir_p(STORE_DIR)
    end

    def save_result(name, data)
      path = store_path(name)
      db = DuckDB::Database.open
      con = db.connect

      return if data[:columns].blank? || data[:rows].blank?

      cols = data[:columns].map { |c| "\"#{c[:name]}\" VARCHAR" }.join(", ")
      con.query("CREATE TABLE result (#{cols})")

      data[:rows].each do |row|
        values = row.map { |v| v.nil? ? "NULL" : "'#{v.to_s.gsub("'", "''")}'" }.join(", ")
        con.query("INSERT INTO result VALUES (#{values})")
      end

      con.query("COPY result TO '#{path}' (FORMAT PARQUET)")
      { name: name, path: path, row_count: data[:rows].size, columns: data[:columns].size }
    ensure
      con&.close
      db&.close
    end

    def query(sql)
      db = DuckDB::Database.open
      con = db.connect

      # Register all cached results as views
      cached_results.each do |name|
        path = store_path(name)
        con.query("CREATE VIEW \"#{name}\" AS SELECT * FROM read_parquet('#{path}')")
      end

      # Also register _last_result
      last = last_result_path
      if last && File.exist?(last)
        con.query("CREATE VIEW _last_result AS SELECT * FROM read_parquet('#{last}')")
      end

      result = con.query(sql)
      columns = result.columns.map { |col| { name: col.name, type: col.type } }
      rows = result.map { |row| row.map { |v| v&.to_s } }

      { columns: columns, rows: rows }
    ensure
      con&.close
      db&.close
    end

    def column_stats(name, column_name)
      path = store_path(name)
      raise "Result '#{name}' not found" unless File.exist?(path)

      db = DuckDB::Database.open
      con = db.connect

      stats_sql = <<~SQL
        SELECT
          COUNT(*) as total_count,
          COUNT("#{column_name}") as non_null_count,
          COUNT(*) - COUNT("#{column_name}") as null_count,
          COUNT(DISTINCT "#{column_name}") as distinct_count,
          MIN("#{column_name}") as min_value,
          MAX("#{column_name}") as max_value
        FROM read_parquet('#{path}')
      SQL

      result = con.query(stats_sql)
      row = result.first

      # Get top values
      top_sql = <<~SQL
        SELECT "#{column_name}" as value, COUNT(*) as count
        FROM read_parquet('#{path}')
        WHERE "#{column_name}" IS NOT NULL
        GROUP BY "#{column_name}"
        ORDER BY count DESC
        LIMIT 10
      SQL

      top_result = con.query(top_sql)
      top_values = top_result.map { |r| { value: r[0]&.to_s, count: r[1].to_i } }

      {
        column: column_name,
        total_count: row[0].to_i,
        non_null_count: row[1].to_i,
        null_count: row[2].to_i,
        distinct_count: row[3].to_i,
        min_value: row[4]&.to_s,
        max_value: row[5]&.to_s,
        top_values: top_values
      }
    ensure
      con&.close
      db&.close
    end

    def pivot(name, group_col:, pivot_col:, value_col:, agg: "SUM")
      path = store_path(name)
      raise "Result '#{name}' not found" unless File.exist?(path)

      db = DuckDB::Database.open
      con = db.connect

      sql = <<~SQL
        PIVOT (SELECT * FROM read_parquet('#{path}'))
        ON "#{pivot_col}"
        USING #{agg}("#{value_col}")
        GROUP BY "#{group_col}"
      SQL

      result = con.query(sql)
      columns = result.columns.map { |col| { name: col.name, type: col.type } }
      rows = result.map { |row| row.map { |v| v&.to_s } }

      { columns: columns, rows: rows }
    ensure
      con&.close
      db&.close
    end

    def diff(name_a, name_b)
      path_a = store_path(name_a)
      path_b = store_path(name_b)
      raise "Result '#{name_a}' not found" unless File.exist?(path_a)
      raise "Result '#{name_b}' not found" unless File.exist?(path_b)

      db = DuckDB::Database.open
      con = db.connect

      # Rows in A but not B
      only_a = con.query("SELECT *, 'only_in_a' as _diff FROM read_parquet('#{path_a}') EXCEPT SELECT *, 'only_in_a' FROM read_parquet('#{path_b}')")
      # Rows in B but not A
      only_b = con.query("SELECT *, 'only_in_b' as _diff FROM read_parquet('#{path_b}') EXCEPT SELECT *, 'only_in_b' FROM read_parquet('#{path_a}')")

      cols_a = only_a.columns.map { |c| { name: c.name, type: c.type } }
      rows_a = only_a.map { |r| r.map { |v| v&.to_s } }
      rows_b = only_b.map { |r| r.map { |v| v&.to_s } }

      { columns: cols_a, only_in_a: rows_a, only_in_b: rows_b }
    ensure
      con&.close
      db&.close
    end

    def cached_results
      Dir.glob(STORE_DIR.join("*.parquet")).map { |f| File.basename(f, ".parquet") }.sort
    end

    def delete_result(name)
      path = store_path(name)
      File.delete(path) if File.exist?(path)
    end

    private

    def store_path(name)
      STORE_DIR.join("#{name.gsub(/[^a-zA-Z0-9_-]/, '_')}.parquet")
    end

    def last_result_path
      files = Dir.glob(STORE_DIR.join("*.parquet"))
      files.max_by { |f| File.mtime(f) }
    end
  end
end
