class QueryStatusChannel < ApplicationCable::Channel
  def subscribed
    query = Query.find(params[:query_id])
    stream_for query
  end
end
