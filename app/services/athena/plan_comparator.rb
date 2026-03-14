module Athena
  class PlanComparator
    def initialize(plan_a, plan_b)
      @plan_a = plan_a
      @plan_b = plan_b
    end

    def compare
      return { error: "Both plans required" } unless @plan_a && @plan_b

      diff = {
        structural_match: structurally_equal?(@plan_a, @plan_b),
        nodes_a: count_nodes(@plan_a),
        nodes_b: count_nodes(@plan_b),
        differences: find_differences(@plan_a, @plan_b, [])
      }

      diff
    end

    private

    def structurally_equal?(a, b)
      return false unless a && b
      return false unless a.type == b.type
      return false unless a.children.size == b.children.size

      a.children.zip(b.children).all? { |ca, cb| structurally_equal?(ca, cb) }
    end

    def count_nodes(node)
      return 0 unless node
      1 + node.children.sum { |c| count_nodes(c) }
    end

    def find_differences(a, b, path)
      diffs = []

      if a && b
        if a.type != b.type
          diffs << { path: path, type: "changed", from: a.type, to: b.type }
        elsif a.detail != b.detail
          diffs << { path: path, type: "detail_changed", node_type: a.type, from: a.detail, to: b.detail }
        end

        if a.estimated_rows != b.estimated_rows
          diffs << { path: path, type: "rows_changed", node_type: a.type, from: a.estimated_rows, to: b.estimated_rows }
        end

        max_children = [a.children.size, b.children.size].max
        max_children.times do |i|
          child_a = a.children[i]
          child_b = b.children[i]
          child_path = path + [i]

          if child_a && !child_b
            diffs << { path: child_path, type: "removed", node_type: child_a.type }
          elsif !child_a && child_b
            diffs << { path: child_path, type: "added", node_type: child_b.type }
          elsif child_a && child_b
            diffs.concat(find_differences(child_a, child_b, child_path))
          end
        end
      elsif a && !b
        diffs << { path: path, type: "removed", node_type: a.type }
      elsif !a && b
        diffs << { path: path, type: "added", node_type: b.type }
      end

      diffs
    end
  end
end
