# frozen_string_literal: true

class AddLearnerTypeToStudentProfiles < ActiveRecord::Migration[7.0]
  def up
    add_column :student_profiles, :learner_type, :integer, default: 0, null: false

    execute <<~SQL.squish
      UPDATE student_profiles
      SET learner_type = 1
      WHERE parent_name IS NOT NULL AND BTRIM(parent_name) <> ''
    SQL
  end

  def down
    remove_column :student_profiles, :learner_type
  end
end