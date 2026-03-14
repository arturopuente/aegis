module Sql
  class ParameterExtractor
    LITERAL_PATTERN = /
      (?<prefix>\w+\s*=\s*)    # column =
      (?<value>                 # the literal value
        '(?:[^']*)'             # string literal
        | \d{4}-\d{2}-\d{2}    # date literal
        | \d+\.?\d*             # numeric literal
      )
    /x

    def initialize(sql:, selection_start: nil, selection_end: nil)
      @sql = sql
      @start = selection_start&.to_i
      @end = selection_end&.to_i
    end

    def extract
      if @start && @end && @end > @start
        extract_selection
      else
        extract_all
      end
    end

    private

    def extract_selection
      selected = @sql[@start...@end].strip
      return { sql: @sql, parameters: [] } if selected.empty?

      param_name = infer_name(selected, @start)
      param_type = infer_type(selected)

      new_sql = @sql.dup
      new_sql[@start...@end] = "{{#{param_name}}}"

      param = {
        name: param_name,
        type: param_type,
        default: selected.gsub(/\A'|'\z/, "")
      }

      { sql: new_sql, parameters: [param] }
    end

    def extract_all
      params = []
      new_sql = @sql.dup
      offset = 0

      @sql.scan(LITERAL_PATTERN) do
        match = Regexp.last_match
        value = match[:value]
        pos = match.begin(:value)

        # Look backwards for column name
        prefix_text = @sql[0...pos]
        col_match = prefix_text.match(/(\w+)\s*=\s*\z/)
        next unless col_match

        col_name = col_match[1]
        param_name = col_name.downcase
        param_type = infer_type(value)

        clean_value = value.gsub(/\A'|'\z/, "")

        # Skip if already parameterized
        next if params.any? { |p| p[:name] == param_name }

        params << {
          name: param_name,
          type: param_type,
          default: clean_value
        }

        placeholder = "{{#{param_name}}}"
        adjusted_pos = pos + offset
        new_sql[adjusted_pos, value.length] = placeholder
        offset += placeholder.length - value.length
      end

      { sql: new_sql, parameters: params }
    end

    def infer_name(value, position)
      # Look for column = value pattern before the selection
      prefix = @sql[0...position]
      if prefix =~ /(\w+)\s*=\s*['"]?\s*\z/
        $1.downcase
      else
        "param_#{position}"
      end
    end

    def infer_type(value)
      case value
      when /\A\d{4}-\d{2}-\d{2}\z/ then "date"
      when /\A\d{4}-\d{2}-\d{2}[T ]\d{2}:\d{2}/ then "datetime"
      when /\A\d+\z/ then "integer"
      when /\A\d+\.\d+\z/ then "float"
      else "string"
      end
    end
  end
end
