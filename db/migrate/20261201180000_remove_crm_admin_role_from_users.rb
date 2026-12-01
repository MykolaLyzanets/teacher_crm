# frozen_string_literal: true

class RemoveCrmAdminRoleFromUsers < ActiveRecord::Migration[7.0]
  CRM_ADMIN_ROLE = 3

  def up
    User.where(role: CRM_ADMIN_ROLE).delete_all
  end

  def down
    raise ActiveRecord::IrreversibleMigration
  end
end