# frozen_string_literal: true

class AddPreferredContactToStudentProfiles < ActiveRecord::Migration[7.0]
  def change
    add_column :student_profiles, :preferred_contact_method, :integer, default: 0, null: false
    add_column :student_profiles, :preferred_contact_value, :string
  end
end