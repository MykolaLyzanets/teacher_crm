# frozen_string_literal: true

class CreateUsers < ActiveRecord::Migration[7.0]
  def change
    create_table :users do |t|
      t.string :email, null: false, default: ''
      t.string :encrypted_password, null: false, default: ''
      t.string :reset_password_token
      t.datetime :reset_password_sent_at
      t.datetime :remember_created_at

      t.string :full_name, null: false
      t.integer :role, null: false, default: 0
      t.bigint :workspace_id
      t.string :provider
      t.string :uid
      t.jsonb :appearance, null: false, default: {}

      t.timestamps null: false
    end

    add_index :users, :email, unique: true
    add_index :users, :reset_password_token, unique: true
    add_index :users, :workspace_id
    add_index :users, :role
    add_index :users, %i[provider uid],
              unique: true,
              where: 'uid IS NOT NULL',
              name: 'index_users_on_provider_and_uid'
  end
end