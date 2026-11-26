# frozen_string_literal: true

class LessonStudent < ApplicationRecord
  belongs_to :lesson
  belongs_to :student_profile, foreign_key: :student_id, inverse_of: :lesson_students
end
