class CreateQueries < ActiveRecord::Migration[8.1]
  def change
    create_table :queries do |t|
      t.text :sql, null: false
      t.string :athena_query_id
      t.string :workgroup
      t.string :database
      t.string :status
      t.bigint :bytes_scanned
      t.bigint :execution_time_ms
      t.boolean :result_reused, default: false
      t.text :error_message
      t.text :explain_plan
      t.string :auto_summary
      t.string :chain_id
      t.integer :chain_position
      t.timestamps
    end

    add_index :queries, :athena_query_id, unique: true
    add_index :queries, :status
    add_index :queries, :created_at
  end
end
