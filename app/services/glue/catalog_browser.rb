module Glue
  class CatalogBrowser
    def databases
      results = []
      next_token = nil

      loop do
        resp = client.get_databases(catalog_id: catalog_id, next_token: next_token)
        results.concat(resp.database_list.map { |db| { name: db.name, description: db.description } })
        next_token = resp.next_token
        break unless next_token
      end

      results.sort_by { |db| db[:name] }
    end

    def tables(database:)
      results = []
      next_token = nil

      loop do
        resp = client.get_tables(database_name: database, next_token: next_token)
        results.concat(resp.table_list.map { |t|
          {
            name: t.name,
            database: database,
            storage_format: t.storage_descriptor&.input_format&.then { |f| format_label(f) },
            partition_keys: t.partition_keys&.map { |p| { name: p.name, type: p.type } } || [],
            update_time: t.update_time,
            parameters: t.parameters || {}
          }
        })
        next_token = resp.next_token
        break unless next_token
      end

      results.sort_by { |t| t[:name] }
    end

    def table_detail(database:, table_name:)
      resp = client.get_table(database_name: database, name: table_name)
      table = resp.table

      params = table.parameters || {}
      projection_enabled = params["projection.enabled"]&.downcase == "true"

      {
        name: table.name,
        database: database,
        update_time: table.update_time,
        create_time: table.create_time,
        storage_format: table.storage_descriptor&.input_format&.then { |f| format_label(f) },
        location: table.storage_descriptor&.location,
        columns: table.storage_descriptor&.columns&.map { |c| { name: c.name, type: c.type, comment: c.comment } } || [],
        partition_keys: table.partition_keys&.map { |p| { name: p.name, type: p.type } } || [],
        partition_projection: projection_enabled,
        table_type: table.table_type,
        parameters: params
      }
    rescue Aws::Glue::Errors::EntityNotFoundException
      nil
    end

    def table_freshness(database:, table_name:)
      resp = client.get_table(database_name: database, name: table_name)
      table = resp.table

      {
        name: table.name,
        database: database,
        update_time: table.update_time,
        create_time: table.create_time,
        storage_format: table.storage_descriptor&.input_format&.then { |f| format_label(f) },
        location: table.storage_descriptor&.location,
        columns: table.storage_descriptor&.columns&.map { |c| { name: c.name, type: c.type } } || [],
        partition_keys: table.partition_keys&.map { |p| { name: p.name, type: p.type } } || []
      }
    rescue Aws::Glue::Errors::EntityNotFoundException
      nil
    end

    def partitions(database:, table_name:)
      results = []
      next_token = nil

      loop do
        params = { database_name: database, table_name: table_name }
        params[:next_token] = next_token if next_token
        resp = client.get_partitions(**params)
        results.concat(resp.partitions.map { |p|
          {
            values: p.values,
            creation_time: p.creation_time,
            last_access_time: p.last_access_time,
            location: p.storage_descriptor&.location
          }
        })
        next_token = resp.next_token
        break unless next_token
        break if results.size >= 10_000 # cap to avoid runaway
      end

      results
    rescue Aws::Glue::Errors::EntityNotFoundException
      []
    end

    def format_label(input_format)
      case input_format
      when /parquet/i then "Parquet"
      when /orc/i then "ORC"
      when /json/i then "JSON"
      when /csv|text/i then "CSV"
      else input_format&.split(".")&.last
      end
    end

    def format_cost_tier(format)
      case format
      when "Parquet", "ORC" then "low"
      when "JSON" then "medium"
      when "CSV" then "high"
      else "unknown"
      end
    end

    private

    def client
      @client ||= Aws::Glue::Client.new
    end

    def catalog_id
      nil # uses default catalog
    end
  end
end
