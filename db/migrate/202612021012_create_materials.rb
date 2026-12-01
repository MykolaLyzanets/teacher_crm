# frozen_string_literal: true

class CreateMaterials < ActiveRecord::Migration[7.0]
  def change
    create_table :materials do |t|
      t.references :workspace, null: false, foreign_key: true
      t.references :teacher, null: false, foreign_key: { to_table: :teacher_profiles }
      t.bigint :lesson_id
      t.string :title, null: false
      t.text :description
      t.string :subject
      t.integer :status, null: false, default: 0
      t.integer :kind, null: false, default: 0
      t.string :file
      t.string :external_url
      t.references :homework, foreign_key: true
      t.integer :byte_size
      t.string :content_type
      t.integer :duration_seconds
      t.integer :attachment_role, null: false, default: 0
      t.references :homework_response, foreign_key: true

      t.timestamps
    end

    create_table :material_students do |t|
      t.references :material, null: false, foreign_key: true
      t.references :student, null: false, foreign_key: { to_table: :student_profiles }

      t.timestamps
    end

    add_index :material_students, %i[material_id student_id], unique: true, name: 'idx_material_students_unique'
    add_index :materials, :lesson_id
    add_foreign_key :materials, :lessons
  end
end