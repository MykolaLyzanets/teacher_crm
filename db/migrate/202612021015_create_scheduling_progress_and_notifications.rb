# frozen_string_literal: true

# rubocop:disable Metrics/ClassLength
class CreateSchedulingProgressAndNotifications < ActiveRecord::Migration[7.0]
  def change
    create_table :lesson_schedules do |t|
      t.references :workspace, null: false, foreign_key: true
      t.references :teacher, null: false, foreign_key: { to_table: :teacher_profiles }
      t.string :subject, null: false
      t.integer :lesson_type, null: false, default: 0
      t.integer :location, null: false, default: 0
      t.string :meeting_link
      t.string :location_text
      t.text :notes
      t.integer :price_cents, null: false, default: 0
      t.string :currency, null: false, default: 'UAH'
      t.integer :recurrence, null: false, default: 0
      t.string :weekdays, null: false, default: [], array: true
      t.time :start_time, null: false
      t.time :end_time, null: false
      t.date :starts_on, null: false
      t.date :ends_on, null: false

      t.timestamps
    end

    create_table :lesson_schedule_students do |t|
      t.references :lesson_schedule, null: false, foreign_key: true
      t.references :student, null: false, foreign_key: { to_table: :student_profiles }

      t.timestamps
    end

    add_index :lesson_schedule_students, %i[lesson_schedule_id student_id],
              unique: true, name: 'idx_schedule_students_unique'

    create_table :lesson_students do |t|
      t.references :lesson, null: false, foreign_key: true
      t.references :student, null: false, foreign_key: { to_table: :student_profiles }

      t.timestamps
    end

    add_index :lesson_students, %i[lesson_id student_id], unique: true

    create_table :notifications do |t|
      t.references :user, null: false, foreign_key: { on_delete: :cascade }
      t.references :workspace, null: false, foreign_key: { on_delete: :cascade }
      t.integer :event_type, null: false
      t.string :title, null: false
      t.text :message
      t.datetime :read_at
      t.references :notifiable, polymorphic: true

      t.timestamps
    end

    add_index :notifications, :created_at
    add_index :notifications, :event_type
    add_index :notifications, :read_at
    add_index :notifications, %i[user_id workspace_id read_at created_at],
              name: 'idx_notifications_user_workspace_read'
    add_index :notifications, %i[user_id event_type notifiable_type notifiable_id],
              unique: true, name: 'idx_notifications_unique_event'

    create_table :student_notes do |t|
      t.references :student, null: false, foreign_key: { to_table: :student_profiles }
      t.references :author, null: false, foreign_key: { to_table: :users }

      t.text :content, null: false

      t.timestamps
    end

    add_index :student_notes, %i[student_id created_at], name: 'idx_student_notes_student_created'

    create_table :student_prices do |t|
      t.references :workspace, null: false, foreign_key: true
      t.references :student, null: false, foreign_key: { to_table: :student_profiles }
      t.integer :price_cents, null: false
      t.string :currency, null: false, default: 'UAH'
      t.date :effective_from, null: false
      t.date :effective_to

      t.timestamps
    end

    add_index :student_prices, %i[student_id effective_from]

    create_table :student_progresses do |t|
      t.references :student, null: false, foreign_key: { to_table: :student_profiles }, index: { unique: true }
      t.string :focus
      t.string :goal

      t.timestamps
    end

    create_table :student_progress_milestones do |t|
      t.references :student_progress, null: false, foreign_key: true
      t.string :title, null: false
      t.date :occurred_on, null: false

      t.timestamps
    end

    add_index :student_progress_milestones, %i[student_progress_id occurred_on],
              name: 'idx_student_progress_milestones_occurred'

    create_table :student_progress_skills do |t|
      t.references :student_progress, null: false, foreign_key: true
      t.string :name, null: false
      t.integer :percent, null: false

      t.timestamps
    end

    add_index :student_progress_skills, %i[student_progress_id name],
              unique: true, name: 'idx_student_progress_skills_name'
    add_check_constraint :student_progress_skills,
                         'percent >= 0 AND percent <= 100',
                         name: 'student_progress_skills_percent_range'
  end
end
# rubocop:enable Metrics/ClassLength