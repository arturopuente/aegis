class CommandPaletteController < ApplicationController
  def search
    q = params[:q].to_s.downcase.strip
    results = []

    # Search tables from Glue (cached in-process)
    results.concat(search_tables(q))

    # Search recent queries
    results.concat(search_queries(q))

    render json: results.first(20)
  end

  private

  def search_tables(q)
    @cached_tables ||= begin
      browser = Glue::CatalogBrowser.new
      dbs = browser.databases
      dbs.flat_map { |db|
        browser.tables(database: db[:name]).map { |t|
          full_name = "#{db[:name]}.#{t[:name]}"
          {
            type: "table",
            label: full_name,
            detail: [t[:storage_format], t[:partition_keys].any? ? "partitioned" : nil].compact.join(" | "),
            action: full_name,
            search_text: full_name.downcase
          }
        }
      }
    rescue => e
      Rails.logger.warn "Command palette table search failed: #{e.message}"
      []
    end

    @cached_tables.select { |t| t[:search_text].include?(q) }
  end

  def search_queries(q)
    Query.where("LOWER(sql) LIKE ?", "%#{q}%")
         .where(status: "succeeded")
         .order(created_at: :desc)
         .limit(10)
         .map { |query|
           {
             type: "query",
             label: query.sql.truncate(80),
             detail: query.created_at.strftime("%b %d %H:%M"),
             action: query.sql,
             search_text: query.sql.downcase
           }
         }
  end
end
