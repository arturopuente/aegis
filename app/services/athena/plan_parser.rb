module Athena
  class PlanParser
    Node = Struct.new(:id, :type, :detail, :estimated_rows, :columns, :children, keyword_init: true)

    def initialize(plan_text)
      @plan_text = plan_text
      @node_counter = 0
    end

    def parse
      return nil if @plan_text.blank?

      lines = @plan_text.lines.map(&:rstrip).reject(&:empty?)
      return nil if lines.empty?

      build_tree(lines)
    end

    private

    def build_tree(lines)
      stack = [] # [{node:, indent:}]
      root = nil

      lines.each do |line|
        indent = line[/\A\s*/].length
        content = line.strip
        next if content.empty? || content.start_with?("Query Plan")

        # Strip leading markers like "- " or "Fragment "
        content = content.sub(/\A[-|]\s*/, "")

        node = parse_node(content)
        next unless node

        if stack.empty?
          root = node
          stack << { node: node, indent: indent }
        else
          # Pop stack until we find a parent with lower indent
          while stack.size > 1 && stack.last[:indent] >= indent
            stack.pop
          end

          parent = stack.last[:node]
          parent.children << node
          stack << { node: node, indent: indent }
        end
      end

      root
    end

    def parse_node(content)
      @node_counter += 1

      # Parse patterns like: Output[col1, col2]
      #                       TopN[100 by (col ASC)]
      #                       InnerJoin[expr]
      #                       TableScan[schema.table, ...]
      #                       ScanFilter[expr]
      #                       Aggregate[GROUP BY (...)]
      #                       Exchange[type]

      type = content[/\A(\w+)/, 1] || content
      detail_match = content.match(/\[(.+)\]\s*$/)
      detail = detail_match ? detail_match[1] : nil

      # Extract estimated rows from patterns like "est. 1000 rows" or "rows: 1000"
      estimated_rows = nil
      if content =~ /est\.?\s*(\d[\d,]*)\s*rows/i
        estimated_rows = $1.gsub(",", "").to_i
      elsif content =~ /rows\s*[:=]\s*(\d[\d,]*)/i
        estimated_rows = $1.gsub(",", "").to_i
      end

      # Extract columns from Output nodes
      columns = []
      if type == "Output" && detail
        columns = detail.split(",").map(&:strip)
      end

      Node.new(
        id: "node_#{@node_counter}",
        type: type,
        detail: detail,
        estimated_rows: estimated_rows,
        columns: columns,
        children: []
      )
    end
  end
end
