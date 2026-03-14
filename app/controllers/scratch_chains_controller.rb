class ScratchChainsController < ApplicationController
  def index
    @chains = ScratchChain.order(updated_at: :desc).limit(20)
    respond_to do |format|
      format.html
      format.json { render json: @chains.as_json(include: :chain_steps) }
    end
  end

  def show
    @chain = ScratchChain.find(params[:id])
    @steps = @chain.chain_steps.ordered.includes(:query)
    respond_to do |format|
      format.html
      format.json { render json: @chain.as_json(include: { chain_steps: { include: :query } }) }
    end
  end

  def create
    @chain = ScratchChain.new(chain_params)
    if @chain.save
      respond_to do |format|
        format.html { redirect_to scratch_chain_path(@chain) }
        format.json { render json: @chain, status: :created }
      end
    else
      render json: { errors: @chain.errors.full_messages }, status: :unprocessable_entity
    end
  end

  def destroy
    @chain = ScratchChain.find(params[:id])
    @chain.destroy
    respond_to do |format|
      format.html { redirect_to scratch_chains_path }
      format.json { head :no_content }
    end
  end

  def add_step
    @chain = ScratchChain.find(params[:id])
    position = (@chain.chain_steps.maximum(:position) || 0) + 1

    @step = @chain.chain_steps.create!(
      position: position,
      sql: params[:sql],
      status: "draft"
    )

    respond_to do |format|
      format.html { redirect_to scratch_chain_path(@chain) }
      format.json { render json: @step }
    end
  end

  def run_step
    @chain = ScratchChain.find(params[:id])
    @step = @chain.chain_steps.find(params[:step_id])
    query = @step.run!(database: @chain.database, workgroup: @chain.workgroup)

    render json: { step_id: @step.id, query_id: query.id, status: @step.status }
  end

  def replay
    @chain = ScratchChain.find(params[:id])
    results = []

    @chain.chain_steps.ordered.each do |step|
      query = step.run!(database: @chain.database, workgroup: @chain.workgroup)
      results << { step_id: step.id, query_id: query.id }
    end

    render json: { chain_id: @chain.id, steps: results }
  end

  def fork
    @chain = ScratchChain.find(params[:id])
    position = params[:position].to_i
    forked = @chain.fork_at(position)

    respond_to do |format|
      format.html { redirect_to scratch_chain_path(forked) }
      format.json { render json: forked.as_json(include: :chain_steps) }
    end
  end

  private

  def chain_params
    params.require(:scratch_chain).permit(:name, :database, :workgroup)
  end
end
