# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'Individual user end-to-end feature journey', :individual_feature, type: :feature, js: true do
  it 'registers, adds 10 students, creates 30 lessons, tops up, cancels with charge, assigns homework' do
    ensure_uah_currency!

    owner = register_individual_via_ui!(
      email: "feat-journey-#{SecureRandom.hex(3)}@example.com",
      full_name: 'Journey Feature'
    )
    expect(owner.workspace).to be_individual

    setup_math_catalog_via_ui!

    students = 10.times.map do |i|
      create_student_via_ui!(
        first_name: format('Journey%02d', i + 1),
        last_name: 'Student',
        email: "j-stu-#{i + 1}-#{SecureRandom.hex(2)}@example.com",
        price_uah: 500
      )
    end
    expect(owner.workspace.student_profiles.kept.count).to eq(10)

    visit students_path
    expect(page).to have_content('Journey01')
    expect(page).to have_content('Journey10')

    base = 8.days.from_now.to_date
    lessons = 30.times.map do |i|
      create_lesson_via_calendar_ui!(
        student: students[i % 10],
        date: (base + i.days).iso8601,
        start_time: format('%02d:00', 9 + (i % 5)),
        end_time: format('%02d:00', 10 + (i % 5))
      )
    end
    expect(lessons.compact.size).to eq(30)
    expect(Lesson.where(teacher_id: owner.teacher_profile.id).count).to eq(30)

    target = students.first
    top_up_student_via_ui!(target, amount_uah: 5000)
    expect(balance_for(target.reload)).to eq(500_000)

    cancel_target = lessons.find { |lesson| lesson.students.include?(target) }
    cancel_lesson_via_ui!(cancel_target, charge: true)
    expect(cancel_target.reload).to be_cancelled
    expect(balance_for(target.reload)).to be < 500_000

    hw_student = students.last
    top_up_student_via_ui!(hw_student, amount_uah: 2000) if balance_for(hw_student).zero?
    past = create_lesson_via_calendar_ui!(student: hw_student, date: 3.days.ago.to_date.iso8601)
    complete_lesson_via_ui!(past)
    expect(past.reload).to be_completed

    assign_homework_via_ui!(title: 'Journey HW', instructions: 'Read chapter')
    expect(Homework.where(teacher_id: owner.teacher_profile.id).count).to be >= 1

    visit dashboard_path
    expect(page).to have_content(/Journey|Доброго/i)

    visit student_path(id: target.id, tab: 'payments')
    expect(page).not_to have_content(/\bPending\b/)

    foreign = create_individual_workspace!(full_name: 'Foreign Feature')
    expect(foreign.student_profiles.count).to eq(0)
    expect(Lesson.where(teacher_id: foreign.owner.teacher_profile.id).count).to eq(0)
  end
end
