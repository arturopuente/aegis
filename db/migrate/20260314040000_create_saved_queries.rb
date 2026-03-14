class CreateSavedQueries < ActiveRecord::Migration[8.1]
  def change
    create_table :saved_queries do |t|
      t.string :name, null: false
      t.text :sql, null: false
      t.string :database
      t.json :parameters, default: []
      t.timestamps
    end

    add_index :saved_queries, :name, unique: true
  end
end
