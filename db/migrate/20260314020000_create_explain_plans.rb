class CreateExplainPlans < ActiveRecord::Migration[8.1]
  def change
    create_table :explain_plans do |t|
      t.references :query, null: false, foreign_key: true
      t.text :raw_plan, null: false
      t.json :parsed_nodes
      t.timestamps
    end
  end
end
