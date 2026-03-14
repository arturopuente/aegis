class SqlController < ApplicationController
  def expand_star
    result = Sql::StarExpander.new(sql: params[:sql], database: params[:database] || "default").expand
    render json: result
  end

  def extract_cte
    result = Sql::CteExtractor.new(
      sql: params[:sql],
      selection_start: params[:selection_start],
      selection_end: params[:selection_end]
    ).extract
    render json: result
  end

  def inline_cte
    result = Sql::CteInliner.new(sql: params[:sql], cte_name: params[:cte_name]).inline
    render json: result
  end

  def join_suggestions
    suggestions = Sql::JoinSuggester.new(sql: params[:sql], database: params[:database] || "default").suggest
    render json: suggestions
  end

  def dead_columns
    dead = Sql::DeadColumnDetector.new(sql: params[:sql]).detect
    render json: dead
  end

  def type_warnings
    warnings = Sql::TypeChecker.new(sql: params[:sql], database: params[:database] || "default").check
    render json: warnings
  end

  def format
    formatted = Sql::Formatter.new(params[:sql]).format
    render json: { sql: formatted }
  end

  def temporal_templates
    render json: [
      { label: "Last 7 days", template: "dt >= date_add('day', -7, current_date)" },
      { label: "Last 30 days", template: "dt >= date_add('day', -30, current_date)" },
      { label: "This month", template: "dt >= date_trunc('month', current_date)" },
      { label: "Last month", template: "dt >= date_trunc('month', date_add('month', -1, current_date)) AND dt < date_trunc('month', current_date)" },
      { label: "This quarter", template: "dt >= date_trunc('quarter', current_date)" },
      { label: "Previous quarter", template: "dt >= date_trunc('quarter', date_add('month', -3, current_date)) AND dt < date_trunc('quarter', current_date)" },
      { label: "Year to date", template: "dt >= date_trunc('year', current_date)" },
      { label: "Last 24 hours", template: "dt >= date_add('hour', -24, current_timestamp)" }
    ]
  end
end
