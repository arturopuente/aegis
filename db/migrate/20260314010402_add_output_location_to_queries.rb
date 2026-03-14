class AddOutputLocationToQueries < ActiveRecord::Migration[8.1]
  def change
    add_column :queries, :output_location, :string
  end
end
