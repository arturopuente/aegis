Rails.application.routes.draw do
  # Define your application routes per the DSL in https://guides.rubyonrails.org/routing.html

  # Reveal health status on /up that returns 200 if the app boots with no exceptions, otherwise 500.
  # Can be used by load balancers and uptime monitors to verify that the app is live.
  get "up" => "rails/health#show", as: :rails_health_check

  # Render dynamic PWA files from app/views/pwa/* (remember to link manifest in application.html.erb)
  # get "manifest" => "rails/pwa#manifest", as: :pwa_manifest
  # get "service-worker" => "rails/pwa#service_worker", as: :pwa_service_worker

  root "queries#index"
  resources :queries, only: [ :index, :create, :show, :destroy ] do
    member do
      get :results
      post :cancel
      post :explain
      get :step_through
    end
    collection { delete :clear }
  end

  # Phase 7: EXPLAIN plan visualization
  resources :explain_plans, only: [ :show, :create ] do
    collection do
      post :compare
    end
    member do
      get :step_through
    end
  end

  resources :pinned_tables, only: [ :create, :destroy ] do
    collection { get :freshness }
  end
  get "workgroups", to: "workgroups#index"

  # Phase 4: Command palette
  get "command_palette/search", to: "command_palette#search"

  # Phase 5: SQL intelligence
  scope :sql, controller: :sql do
    post :expand_star
    post :extract_cte
    post :inline_cte
    post :join_suggestions
    post :dead_columns
    post :type_warnings
    post :format
    get  :temporal_templates
  end

  # Phase 6: Cost awareness
  scope :cost, controller: :cost do
    post :analyze
    post :explain
    post :rewrite_suggestions
  end

  # Phase 8: Result set power features
  scope :results, controller: :results do
    post :save
    post :query_local
    get  :column_stats
    post :pivot
    post :diff
    get  :export
    get  :chart_data
    get  :cached_list
  end

  # Phase 9: Scratch chains
  resources :scratch_chains, only: [ :index, :show, :create, :destroy ] do
    member do
      post :add_step
      post :run_step
      post :replay
      post :fork
    end
  end

  # Phase 10: Operations dashboard
  get  "operations",          to: "operations#index"
  get  "operations/sessions", to: "operations#sessions"
  post "operations/kill",     to: "operations#kill"
  get  "operations/timeline", to: "operations#timeline"
  get  "operations/table_health", to: "operations#table_health"

  # Phase 11: Smart parameterization
  resources :saved_queries do
    member do
      post :run
    end
    collection do
      post :extract_params
      get  :column_values
    end
  end

  # Phase 3: Schema browser
  scope :schema, controller: :schema_browser, as: :schema_browser do
    get :databases
    get :tables
    get :columns
    get :partitions
    get :s3_stats
    get :relationships
  end
end
