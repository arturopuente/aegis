class WorkgroupsController < ApplicationController
  def index
    stats = Athena::WorkgroupStats.new
    @workgroups = stats.list_workgroups

    # Per-workgroup spend from local query history
    @spend = Query.where("created_at >= ?", Time.current.beginning_of_day)
      .where.not(workgroup: nil)
      .group(:workgroup)
      .sum(:bytes_scanned)
      .transform_values { |bytes| (bytes.to_f / 1.terabyte * 5).round(4) }

    render json: @workgroups.map { |wg|
      wg.merge(daily_spend: @spend[wg[:name]] || 0)
    }
  rescue => e
    render json: { error: e.message }, status: :service_unavailable
  end
end
