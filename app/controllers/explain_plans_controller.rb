class ExplainPlansController < ApplicationController
  def show
    @plan = ExplainPlan.find(params[:id])
    respond_to do |format|
      format.html
      format.json { render json: { plan: @plan.parsed, raw: @plan.raw_plan } }
    end
  end

  def create
    sql = params[:sql]
    database = params[:database] || "default"
    workgroup = params[:workgroup] || "primary"

    explainer = Athena::QueryExplainer.new(database: database, workgroup: workgroup)
    result = explainer.explain(sql)

    if result[:error]
      render json: { error: result[:error] }, status: :unprocessable_entity
      return
    end

    query = Query.find(result[:query_id])
    plan = ExplainPlan.create!(query: query, raw_plan: result[:plan])
    plan.parse_and_save!

    respond_to do |format|
      format.html { redirect_to explain_plan_path(plan) }
      format.json { render json: { id: plan.id, plan: plan.parsed, raw: plan.raw_plan } }
    end
  end

  def compare
    plan_a = ExplainPlan.find(params[:plan_id_a])
    plan_b = ExplainPlan.find(params[:plan_id_b])

    # Reconstruct node trees from JSON
    parser_a = Athena::PlanParser.new(plan_a.raw_plan)
    parser_b = Athena::PlanParser.new(plan_b.raw_plan)

    tree_a = parser_a.parse
    tree_b = parser_b.parse

    comparator = Athena::PlanComparator.new(tree_a, tree_b)
    diff = comparator.compare

    respond_to do |format|
      format.html do
        @plan_a = plan_a
        @plan_b = plan_b
        @diff = diff
        render :compare
      end
      format.json { render json: { plan_a: plan_a.parsed, plan_b: plan_b.parsed, diff: diff } }
    end
  end

  def step_through
    @query = Query.find(params[:query_id])
    parser = Sql::Parser.new(@query.sql)
    @ctes = parser.ctes

    respond_to do |format|
      format.html
      format.json { render json: @ctes }
    end
  end
end
