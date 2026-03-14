class QueriesController < ApplicationController
  def index
    @queries = Query.recent.limit(50)
    @query = Query.new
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
  end

  def results
    @query = Query.find(params[:id])

    runner = Athena::QueryRunner.new(@query)
    render json: runner.fetch_results
  end

  private

  def query_params
    params.require(:query).permit(:sql, :database, :workgroup)
  end
end
