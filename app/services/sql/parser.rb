module Sql
  class Parser
    CTE_PATTERN = /WITH\s+((?:\w+\s+AS\s*\((?:[^()]*|\((?:[^()]*|\([^()]*\))*\))*\)\s*,?\s*)+)/im
    SINGLE_CTE_PATTERN = /(\w+)\s+AS\s*\((?:[^()]*|\((?:[^()]*|\([^()]*\))*\))*\)/im
    SELECT_STAR_PATTERN = /SELECT\s+(?:(\w+)\.)?\*/i
    FROM_PATTERN = /FROM\s+(?:(\w+)\.)?(\w+)(?:\s+(?:AS\s+)?(\w+))?/i
    JOIN_PATTERN = /JOIN\s+(?:(\w+)\.)?(\w+)(?:\s+(?:AS\s+)?(\w+))?\s+ON\s+/i
    WHERE_PATTERN = /WHERE\s+([\s\S]*?)(?=\bGROUP\s+BY\b|\bORDER\s+BY\b|\bHAVING\b|\bLIMIT\b|\bUNION\b|\z)/i
    GROUP_BY_PATTERN = /GROUP\s+BY\s+([\s\S]*?)(?=\bORDER\s+BY\b|\bHAVING\b|\bLIMIT\b|\bUNION\b|\z)/i
    ORDER_BY_PATTERN = /ORDER\s+BY\s+([\s\S]*?)(?=\bLIMIT\b|\bUNION\b|\z)/i

    attr_reader :sql

    def initialize(sql)
      @sql = sql.strip
    end

    def ctes
      results = []
      if (match = sql.match(CTE_PATTERN))
        cte_block = match[1]
        cte_block.scan(SINGLE_CTE_PATTERN) do |name|
          # Re-match to get the full CTE body
          if cte_block =~ /(#{Regexp.escape(name[0])}\s+AS\s*\((?:[^()]*|\((?:[^()]*|\([^()]*\))*\))*\))/im
            results << { name: name[0], full_text: $1 }
          end
        end
      end
      results
    end

    def select_columns
      # Strip CTE prefix to get the main SELECT
      main_query = strip_ctes
      return [] unless main_query =~ /SELECT\s+(.*?)\s+FROM/im

      col_text = $1
      return ["*"] if col_text.strip == "*"

      parse_column_list(col_text)
    end

    RESERVED_WORDS = %w[
      JOIN INNER LEFT RIGHT FULL OUTER CROSS ON WHERE GROUP ORDER HAVING LIMIT
      UNION INTERSECT EXCEPT SET SELECT FROM AS AND OR NOT IN IS BETWEEN LIKE
      WITH WHEN THEN ELSE END CASE NULL TRUE FALSE
    ].to_set.freeze

    def from_tables
      tables = []
      main_query = strip_ctes
      main_query.scan(/(?:FROM|JOIN)\s+(?:(\w+)\.)?(\w+)(?:\s+AS\s+(\w+)|\s+(?!JOIN\b|INNER\b|LEFT\b|RIGHT\b|FULL\b|OUTER\b|CROSS\b|ON\b|WHERE\b|GROUP\b|ORDER\b|HAVING\b|LIMIT\b|UNION\b|SET\b|SELECT\b)(\w+))?/i) do |db, table, as_alias, implicit_alias|
        tables << { database: db, table: table, alias: as_alias || implicit_alias }
      end
      tables
    end

    def where_columns
      main_query = strip_ctes
      return [] unless main_query =~ WHERE_PATTERN
      extract_column_refs($1)
    end

    def group_by_columns
      main_query = strip_ctes
      return [] unless main_query =~ GROUP_BY_PATTERN
      extract_column_refs($1)
    end

    def order_by_columns
      main_query = strip_ctes
      return [] unless main_query =~ ORDER_BY_PATTERN
      extract_column_refs($1)
    end

    def has_select_star?
      strip_ctes =~ SELECT_STAR_PATTERN
    end

    def partition_filters(partition_keys)
      where_cols = where_columns.map(&:downcase)
      partition_keys.map { |pk|
        {
          key: pk,
          filtered: where_cols.include?(pk.downcase)
        }
      }
    end

    private

    def strip_ctes
      sql.sub(CTE_PATTERN, "").strip
    end

    def parse_column_list(text)
      # Simple comma-split that respects parentheses
      cols = []
      depth = 0
      current = +""
      text.each_char do |c|
        case c
        when "(" then depth += 1; current << c
        when ")" then depth -= 1; current << c
        when ","
          if depth == 0
            cols << current.strip
            current = +""
          else
            current << c
          end
        else
          current << c
        end
      end
      cols << current.strip unless current.strip.empty?
      cols
    end

    def extract_column_refs(text)
      # Extract column references, stripping table aliases
      refs = []
      text.scan(/(?:(\w+)\.)?(\w+)/i) do |_qualifier, col|
        refs << col unless sql_keyword?(col)
      end
      refs.uniq
    end

    def sql_keyword?(word)
      %w[AND OR NOT IN IS NULL TRUE FALSE BETWEEN LIKE ASC DESC
         NULLS FIRST LAST CASE WHEN THEN ELSE END AS SELECT FROM].include?(word.upcase)
    end
  end
end
