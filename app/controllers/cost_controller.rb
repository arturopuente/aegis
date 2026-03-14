class CostController < ApplicationController
  def analyze
    estimator = Athena::CostEstimator.new(
      sql: params[:sql],
      database: params[:database] || "default"
    )
    render json: estimator.analyze
  end

  def explain
    explainer = Athena::QueryExplainer.new(
      database: params[:database] || "default",
      workgroup: params[:workgroup] || "primary"
    )
    result = explainer.explain(params[:sql])
    render json: result
  end

  def rewrite_suggestions
    rewriter = Athena::QueryRewriter.new(
      sql: params[:sql],
      database: params[:database] || "default",
      workgroup: params[:workgroup] || "primary"
    )
    rewrites = rewriter.suggest_rewrites
    render json: rewrites
  end
end
