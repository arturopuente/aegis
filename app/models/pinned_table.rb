class PinnedTable < ApplicationRecord
  validates :database, :table_name, presence: true
  validates :table_name, uniqueness: { scope: :database }

  scope :ordered, -> { order(:position, :table_name) }

  def full_name
    "#{database}.#{table_name}"
  end
end
