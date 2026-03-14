module Sql
  class Formatter
    INDENT = "  "

    CLAUSE_KEYWORDS = /\b(SELECT|FROM|WHERE|AND|OR|JOIN|INNER\s+JOIN|LEFT\s+JOIN|RIGHT\s+JOIN|FULL\s+JOIN|CROSS\s+JOIN|ON|GROUP\s+BY|ORDER\s+BY|HAVING|LIMIT|UNION|UNION\s+ALL|INTERSECT|EXCEPT|WITH|SET|VALUES|INSERT\s+INTO|UPDATE|DELETE\s+FROM|CREATE\s+TABLE|AS)\b/i

    def initialize(sql)
      @sql = sql.strip
    end

    def format
      # Normalize whitespace
      result = @sql.gsub(/\s+/, " ")

      # Add newlines before major clauses
      result = result
        .gsub(/\b(SELECT)\b/i, "\n\\1")
        .gsub(/\b(FROM)\b/i, "\n\\1")
        .gsub(/\b(WHERE)\b/i, "\n\\1")
        .gsub(/\b(AND)\b/i, "\n  \\1")
        .gsub(/\b(OR)\b/i, "\n  \\1")
        .gsub(/\b(INNER\s+JOIN|LEFT\s+JOIN|RIGHT\s+JOIN|FULL\s+JOIN|CROSS\s+JOIN|JOIN)\b/i, "\n\\1")
        .gsub(/\b(ON)\b/i, " \\1")
        .gsub(/\b(GROUP\s+BY)\b/i, "\n\\1")
        .gsub(/\b(ORDER\s+BY)\b/i, "\n\\1")
        .gsub(/\b(HAVING)\b/i, "\n\\1")
        .gsub(/\b(LIMIT)\b/i, "\n\\1")
        .gsub(/\b(UNION\s+ALL|UNION)\b/i, "\n\\1\n")

      # Format CTE blocks
      result = result
        .gsub(/\b(WITH)\b/i, "\\1")
        .gsub(/\)\s*,\s*(\w+)\s+AS\s*\(/i, "),\n\n\\1 AS (")

      # Indent SELECT columns (comma-separated on own lines)
      result = indent_select_list(result)

      # Clean up
      result = result
        .gsub(/\n{3,}/, "\n\n")  # max 2 consecutive newlines
        .gsub(/\n +\n/, "\n\n")  # remove whitespace-only lines
        .strip

      result
    end

    private

    def indent_select_list(sql)
      sql.gsub(/\bSELECT\b(.*?)\bFROM\b/im) do |match|
        select_part = $1.strip
        if select_part.include?(",") && !select_part.include?("(SELECT")
          columns = split_respecting_parens(select_part)
          if columns.size > 1
            formatted_cols = columns.map { |c| "#{INDENT}#{c.strip}" }.join(",\n")
            "SELECT\n#{formatted_cols}\nFROM"
          else
            match
          end
        else
          match
        end
      end
    end

    def split_respecting_parens(text)
      parts = []
      depth = 0
      current = +""
      text.each_char do |c|
        case c
        when "(" then depth += 1; current << c
        when ")" then depth -= 1; current << c
        when ","
          if depth == 0
            parts << current
            current = +""
          else
            current << c
          end
        else
          current << c
        end
      end
      parts << current unless current.strip.empty?
      parts
    end
  end
end
