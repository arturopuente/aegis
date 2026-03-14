class SchemaBrowserController < ApplicationController
  def databases
    @databases = browser.databases
    render partial: "schema_browser/database_list"
  end

  def tables
    @database = params[:database]
    @tables = browser.tables(database: @database)
    render partial: "schema_browser/table_list", locals: { database: @database, tables: @tables }
  end

  def columns
    @database = params[:database]
    @table_name = params[:table]
    detail = browser.table_detail(database: @database, table_name: @table_name)
    render partial: "schema_browser/column_list", locals: { detail: detail }
  end

  def partitions
    @database = params[:database]
    @table_name = params[:table]
    detail = browser.table_detail(database: @database, table_name: @table_name)
    parts = browser.partitions(database: @database, table_name: @table_name)
    render partial: "schema_browser/partition_info", locals: {
      detail: detail,
      partitions: parts
    }
  end

  def s3_stats
    @database = params[:database]
    @table_name = params[:table]
    detail = browser.table_detail(database: @database, table_name: @table_name)

    if detail && detail[:location]
      stats = S3::PathResolver.new(detail[:location]).resolve
      render json: stats
    else
      render json: { error: "No S3 location" }, status: :not_found
    end
  end

  def relationships
    @database = params[:database]
    @table_name = params[:table]
    detail = browser.table_detail(database: @database, table_name: @table_name)

    if detail
      inferrer = Glue::RelationshipInferrer.new(database: @database)
      rels = inferrer.infer_for(table_name: @table_name, columns: detail[:columns])
      render json: rels
    else
      render json: []
    end
  end

  private

  def browser
    @browser ||= Glue::CatalogBrowser.new
  end
end
