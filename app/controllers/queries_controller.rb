class QueriesController < ApplicationController
  def index
    @queries = Query.recent.limit(50)
    @query = Query.new
    @running_queries = Query.running.order(created_at: :desc)
    @pinned_tables = PinnedTable.ordered
    @daily_stats = daily_stats
  end

  def create
    @query = Query.new(query_params)

    if @query.save
      runner = Athena::QueryRunner.new(@query)
      runner.submit!

      Thread.new do
        runner.poll_until_complete!
      rescue => e
        Rails.logger.error "Poll error for query #{@query.id}: #{e.message}"
        @query.update(status: "failed", error_message: e.message) unless @query.terminal?
      end

      respond_to do |format|
        format.turbo_stream
        format.html { redirect_to queries_path }
      end
    else
      redirect_to queries_path, alert: @query.errors.full_messages.join(", ")
    end
  end

  def destroy
    @query = Query.find(params[:id])
    @query.destroy
    respond_to do |format|
      format.turbo_stream { render turbo_stream: turbo_stream.remove(@query) }
      format.html { redirect_to queries_path }
    end
  end

  def clear
    Query.delete_all
    redirect_to queries_path
  end

  def show
    @query = Query.find(params[:id])
    respond_to do |format|
      format.html
      format.json { render json: @query.as_json }
    end
  end

  def results
    @query = Query.find(params[:id])

    runner = Athena::QueryRunner.new(@query)
    render json: runner.fetch_results
  end

  def cancel
    @query = Query.find(params[:id])
    unless @query.terminal?
      runner = Athena::QueryRunner.new(@query)
      runner.cancel!
    end
    respond_to do |format|
      format.turbo_stream { render turbo_stream: turbo_stream.replace(@query, partial: "queries/query_history_entry", locals: { query: @query }) }
      format.html { redirect_to queries_path }
    end
  end

  def explain
    @query = Query.find(params[:id])
    explainer = Athena::QueryExplainer.new(
      database: @query.database || "default",
      workgroup: @query.workgroup || "primary"
    )
    result = explainer.explain(@query.sql)

    if result[:plan]
      plan = ExplainPlan.create!(query: @query, raw_plan: result[:plan])
      plan.parse_and_save!
      redirect_to explain_plan_path(plan)
    else
      redirect_to queries_path, alert: result[:error] || "EXPLAIN failed"
    end
  end

  def step_through
    @query = Query.find(params[:id])
    parser = Sql::Parser.new(@query.sql)
    @ctes = parser.ctes
  end

  private

  def query_params
    params.require(:query).permit(:sql, :database, :workgroup)
  end

  def daily_stats
    today = Query.where("created_at >= ?", Time.current.beginning_of_day)
    bytes = today.sum(:bytes_scanned) || 0
    {
      bytes_scanned: bytes,
      cost: (bytes.to_f / 1.terabyte * 5).round(4),
      query_count: today.count
    }
  end
end
