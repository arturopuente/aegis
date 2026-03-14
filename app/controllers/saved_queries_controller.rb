class SavedQueriesController < ApplicationController
  def index
    @saved_queries = SavedQuery.order(updated_at: :desc)
    respond_to do |format|
      format.html
      format.json { render json: @saved_queries }
    end
  end

  def show
    @saved_query = SavedQuery.find(params[:id])
    respond_to do |format|
      format.html
      format.json { render json: @saved_query }
    end
  end

  def create
    @saved_query = SavedQuery.new(saved_query_params)
    if @saved_query.save
      respond_to do |format|
        format.html { redirect_to saved_query_path(@saved_query) }
        format.json { render json: @saved_query, status: :created }
      end
    else
      render json: { errors: @saved_query.errors.full_messages }, status: :unprocessable_entity
    end
  end

  def update
    @saved_query = SavedQuery.find(params[:id])
    if @saved_query.update(saved_query_params)
      respond_to do |format|
        format.html { redirect_to saved_query_path(@saved_query) }
        format.json { render json: @saved_query }
      end
    else
      render json: { errors: @saved_query.errors.full_messages }, status: :unprocessable_entity
    end
  end

  def destroy
    @saved_query = SavedQuery.find(params[:id])
    @saved_query.destroy
    respond_to do |format|
      format.html { redirect_to saved_queries_path }
      format.json { head :no_content }
    end
  end

  def run
    @saved_query = SavedQuery.find(params[:id])
    param_values = params[:values]&.to_unsafe_h || {}
    rendered_sql = @saved_query.render_sql(param_values)

    query = Query.create!(
      sql: rendered_sql,
      database: @saved_query.database || params[:database] || "default",
      workgroup: params[:workgroup] || "primary"
    )

    runner = Athena::QueryRunner.new(query)
    runner.submit!

    Thread.new do
      runner.poll_until_complete!
    rescue => e
      Rails.logger.error "Saved query run error: #{e.message}"
      query.update(status: "failed", error_message: e.message) unless query.terminal?
    end

    render json: { query_id: query.id, sql: rendered_sql }
  end

  def extract_params
    result = Sql::ParameterExtractor.new(
      sql: params[:sql],
      selection_start: params[:selection_start],
      selection_end: params[:selection_end]
    ).extract

    render json: result
  end

  def column_values
    database = params[:database] || "default"
    table = params[:table]
    column = params[:column]

    browser = Glue::CatalogBrowser.new
    # Quick query to get distinct values
    sql = "SELECT DISTINCT \"#{column}\" FROM #{database}.#{table} LIMIT 100"

    query = Query.create!(sql: sql, database: database, workgroup: params[:workgroup] || "primary")
    runner = Athena::QueryRunner.new(query)
    runner.submit!
    runner.poll_until_complete!

    if query.reload.succeeded?
      data = runner.fetch_results
      values = data[:rows].map { |r| r[0] }.compact.sort
      render json: { column: column, values: values }
    else
      render json: { column: column, values: [], error: query.error_message }
    end
  end

  private

  def saved_query_params
    params.require(:saved_query).permit(:name, :sql, :database, parameters: [:name, :type, :default, values: []])
  end
end
