class OperationsController < ApplicationController
  def index
    @workgroup = params[:workgroup] || "primary"
  end

  def sessions
    workgroup = params[:workgroup] || "primary"
    browser = Athena::SessionBrowser.new(workgroup: workgroup)
    render json: browser.running_queries
  end

  def kill
    browser = Athena::SessionBrowser.new
    result = browser.kill_query(params[:query_execution_id])
    render json: result
  end

  def timeline
    browser = Athena::SessionBrowser.new
    data = browser.query_timeline(params[:query_execution_id])
    render json: data
  end

  def table_health
    database = params[:database] || "default"
    checker = Glue::TableHealth.new(database: database)
    render json: checker.check_all
  end
end
