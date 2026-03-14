class CreatePinnedTables < ActiveRecord::Migration[8.1]
  def change
    create_table :pinned_tables do |t|
      t.string :database, null: false
      t.string :table_name, null: false
      t.string :region
      t.integer :position
      t.timestamps
    end

    add_index :pinned_tables, [ :database, :table_name ], unique: true
  end
end
