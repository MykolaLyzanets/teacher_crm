# frozen_string_literal: true

class CreateWorkspaces < ActiveRecord::Migration[7.0]
  def change
    create_table :workspaces do |t|
      t.string :name, null: false
      t.integer :workspace_type, null: false, default: 0
      t.bigint :owner_id, null: false

      t.timestamps
    end

    add_index :workspaces, :owner_id, unique: true
    add_index :workspaces, :workspace_type
    add_foreign_key :workspaces, :users, column: :owner_id
    add_foreign_key :users, :workspaces
  end
end