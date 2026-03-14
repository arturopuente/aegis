class CreateScratchChains < ActiveRecord::Migration[8.1]
  def change
    create_table :scratch_chains do |t|
      t.string :name
      t.string :database
      t.string :workgroup
      t.integer :parent_chain_id
      t.integer :fork_position
      t.timestamps
    end

    create_table :chain_steps do |t|
      t.references :scratch_chain, null: false, foreign_key: true
      t.integer :position, null: false
      t.text :sql, null: false
      t.references :query, foreign_key: true
      t.string :status, default: "draft"
      t.timestamps
    end

    add_index :chain_steps, [:scratch_chain_id, :position], unique: true
  end
end
