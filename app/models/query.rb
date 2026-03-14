class Query < ApplicationRecord
  STATUSES = %w[submitted queued running succeeded failed cancelled].freeze

  has_many :explain_plans, dependent: :destroy

  validates :sql, presence: true
  validates :status, inclusion: { in: STATUSES }, allow_nil: true

  scope :recent, -> { order(created_at: :desc) }
  scope :running, -> { where(status: %w[submitted queued running]) }

  def terminal?
    %w[succeeded failed cancelled].include?(status)
  end

  def succeeded?
    status == "succeeded"
  end

  def cost_estimate
    return nil unless bytes_scanned
    (bytes_scanned.to_f / 1.terabyte * 5).round(4)
  end
end
