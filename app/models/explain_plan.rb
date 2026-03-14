class ExplainPlan < ApplicationRecord
  belongs_to :query

  validates :raw_plan, presence: true

  def parsed
    return nil if parsed_nodes.blank?
    parsed_nodes
  end

  def parse_and_save!
    parser = Athena::PlanParser.new(raw_plan)
    root = parser.parse
    update!(parsed_nodes: serialize_node(root)) if root
  end

  private

  def serialize_node(node)
    return nil unless node
    {
      id: node.id,
      type: node.type,
      detail: node.detail,
      estimated_rows: node.estimated_rows,
      columns: node.columns,
      children: node.children.map { |c| serialize_node(c) }
    }
  end
end
