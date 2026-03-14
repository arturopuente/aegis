class ResultsController < ApplicationController
  def save
    query = Query.find(params[:query_id])
    name = params[:name].presence || "query_#{query.id}"

    runner = Athena::QueryRunner.new(query)
    data = runner.fetch_results

    store = Duckdb::LocalStore.new
    info = store.save_result(name, data)

    render json: info
  end

  def query_local
    store = Duckdb::LocalStore.new
    data = store.query(params[:sql])
    render json: data
  end

  def column_stats
    store = Duckdb::LocalStore.new
    stats = store.column_stats(params[:name], params[:column])
    render json: stats
  end

  def pivot
    store = Duckdb::LocalStore.new
    data = store.pivot(
      params[:name],
      group_col: params[:group_col],
      pivot_col: params[:pivot_col],
      value_col: params[:value_col],
      agg: params[:agg] || "SUM"
    )
    render json: data
  end

  def diff
    store = Duckdb::LocalStore.new
    data = store.diff(params[:name_a], params[:name_b])
    render json: data
  end

  def export
    query = Query.find(params[:query_id])
    runner = Athena::QueryRunner.new(query)
    data = runner.fetch_results
    format = params[:export_format] || "csv"

    case format
    when "csv"
      csv = generate_csv(data)
      send_data csv, filename: "query_#{query.id}.csv", type: "text/csv"
    when "json"
      send_data data[:rows].map { |row|
        data[:columns].each_with_index.with_object({}) { |(col, i), h| h[col[:name]] = row[i] }
      }.to_json, filename: "query_#{query.id}.json", type: "application/json"
    when "markdown"
      send_data generate_markdown(data), filename: "query_#{query.id}.md", type: "text/markdown"
    when "insert"
      table = params[:table_name] || "table_name"
      send_data generate_inserts(data, table), filename: "query_#{query.id}.sql", type: "text/sql"
    when "ruby_hash"
      send_data generate_ruby_hash(data), filename: "query_#{query.id}.rb", type: "text/plain"
    when "seeds"
      table = params[:table_name] || "TableName"
      send_data generate_seeds(data, table), filename: "seeds.rb", type: "text/plain"
    else
      render json: { error: "Unknown format: #{format}" }, status: :bad_request
    end
  end

  def chart_data
    query = Query.find(params[:query_id])
    runner = Athena::QueryRunner.new(query)
    data = runner.fetch_results

    # Auto-detect chart columns
    date_col = data[:columns].find { |c| c[:type] =~ /date|timestamp/i }
    numeric_cols = data[:columns].select { |c| c[:type] =~ /int|bigint|double|float|decimal|numeric/i }

    if date_col && numeric_cols.any?
      date_idx = data[:columns].index(date_col)
      num_idx = data[:columns].index(numeric_cols.first)

      labels = data[:rows].map { |r| r[date_idx] }
      values = data[:rows].map { |r| r[num_idx]&.to_f }

      render json: {
        type: "time_series",
        label_column: date_col[:name],
        value_column: numeric_cols.first[:name],
        labels: labels,
        values: values
      }
    elsif numeric_cols.size >= 2
      render json: {
        type: "scatter",
        x_column: numeric_cols[0][:name],
        y_column: numeric_cols[1][:name],
        x_values: data[:rows].map { |r| r[data[:columns].index(numeric_cols[0])]&.to_f },
        y_values: data[:rows].map { |r| r[data[:columns].index(numeric_cols[1])]&.to_f }
      }
    else
      render json: { type: "none", message: "No suitable columns for charting" }
    end
  end

  def cached_list
    store = Duckdb::LocalStore.new
    render json: store.cached_results
  end

  private

  def generate_csv(data)
    require "csv"
    CSV.generate do |csv|
      csv << data[:columns].map { |c| c[:name] }
      data[:rows].each { |row| csv << row }
    end
  end

  def generate_markdown(data)
    cols = data[:columns].map { |c| c[:name] }
    lines = []
    lines << "| #{cols.join(' | ')} |"
    lines << "| #{cols.map { |_| '---' }.join(' | ')} |"
    data[:rows].each { |row| lines << "| #{row.map { |v| v || '' }.join(' | ')} |" }
    lines.join("\n")
  end

  def generate_inserts(data, table)
    cols = data[:columns].map { |c| c[:name] }
    data[:rows].map { |row|
      values = row.map { |v| v.nil? ? "NULL" : "'#{v.to_s.gsub("'", "''")}'" }
      "INSERT INTO #{table} (#{cols.join(', ')}) VALUES (#{values.join(', ')});"
    }.join("\n")
  end

  def generate_ruby_hash(data)
    cols = data[:columns].map { |c| c[:name] }
    "[\n" + data[:rows].map { |row|
      pairs = cols.each_with_index.map { |c, i| "  #{c}: #{row[i].inspect}" }
      "  { #{pairs.join(', ')} }"
    }.join(",\n") + "\n]"
  end

  def generate_seeds(data, model)
    cols = data[:columns].map { |c| c[:name] }
    data[:rows].map { |row|
      attrs = cols.each_with_index.map { |c, i| "#{c}: #{row[i].inspect}" }.join(", ")
      "#{model}.create!(#{attrs})"
    }.join("\n")
  end
end
