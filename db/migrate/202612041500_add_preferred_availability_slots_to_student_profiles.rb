# frozen_string_literal: true

class AddPreferredAvailabilitySlotsToStudentProfiles < ActiveRecord::Migration[7.0]
  def change
    add_column :student_profiles, :preferred_availability_slots, :jsonb, null: false, default: []
  end
end