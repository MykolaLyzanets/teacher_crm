# frozen_string_literal: true

require 'rails_helper'

RSpec.describe StudentProfile do
  it 'deletes lesson_students rows before the profile is removed' do
    lesson = create(:lesson)
    student = lesson.students.first
    LessonStudent.create!(lesson:, student_profile: student)

    student.destroy!

    expect(LessonStudent.where(student_id: student.id)).to be_empty
  end
end
