class PinnedTablesController < ApplicationController
  def freshness
    browser = Glue::CatalogBrowser.new
    data = browser.table_freshness(database: params[:database], table_name: params[:table_name])
    if data
      render json: data
    else
      render json: { error: "Table not found" }, status: :not_found
    end
  rescue => e
    render json: { error: e.message }, status: :service_unavailable
  end

  def create
    @pinned_table = PinnedTable.new(pinned_table_params)
    if @pinned_table.save
      redirect_to root_path
    else
      redirect_to root_path, alert: @pinned_table.errors.full_messages.join(", ")
    end
  end

  def destroy
    @pinned_table = PinnedTable.find(params[:id])
    @pinned_table.destroy
    respond_to do |format|
      format.turbo_stream { render turbo_stream: turbo_stream.remove(@pinned_table) }
      format.html { redirect_to root_path }
    end
  end

  private

  def pinned_table_params
    params.require(:pinned_table).permit(:database, :table_name, :region)
  end
end
