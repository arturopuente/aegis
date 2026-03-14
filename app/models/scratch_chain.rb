class ScratchChain < ApplicationRecord
  has_many :chain_steps, -> { order(position: :asc) }, dependent: :destroy
  belongs_to :parent_chain, class_name: "ScratchChain", optional: true
  has_many :forks, class_name: "ScratchChain", foreign_key: :parent_chain_id

  def display_name
    name.presence || "Chain ##{id}"
  end

  def fork_at(position)
    forked = ScratchChain.create!(
      name: "#{display_name} (fork at #{position})",
      database: database,
      workgroup: workgroup,
      parent_chain_id: id,
      fork_position: position
    )

    # Copy steps up to the fork point
    chain_steps.where("position <= ?", position).each do |step|
      forked.chain_steps.create!(
        position: step.position,
        sql: step.sql,
        query_id: step.query_id,
        status: step.status
      )
    end

    forked
  end
end
