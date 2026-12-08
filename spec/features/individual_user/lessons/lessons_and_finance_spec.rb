# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'Individual user lessons and finance (feature)', :individual_feature, type: :feature, js: true do
  let!(:owner) do
    register_individual_via_ui!(email: "lesson-fin-#{SecureRandom.hex(3)}@example.com", full_name: 'Lesson Finance')
  end
  let!(:subject_record) { setup_math_catalog_via_ui! }
  let!(:student) do
    create_student_via_ui!(
      first_name: 'Pay',
      last_name: 'Student',
      email: "pay-stu-#{SecureRandom.hex(3)}@example.com",
      price_uah: 500
    )
  end

  before { ensure_uah_currency! }

  it 'creates a lesson from the calendar UI for the student' do
    date = 5.days.from_now.to_date.iso8601
    lesson = create_lesson_via_calendar_ui!(student:, date:)

    expect(lesson).to be_present
    expect(lesson.teacher_profile).to eq(owner.teacher_profile)
    expect(lesson.students).to include(student)
    expect(lesson).to be_confirmed
    expect(lesson.price_cents.to_i).to be > 0
    expect(lesson.starts_at.year).to eq(date.to_date.year)
  end

  it 'creates 30 lessons distributed across students via the calendar UI' do
    students = [student] + 9.times.map do |i|
      create_student_via_ui!(
        first_name: "L#{i + 2}",
        last_name: 'Batch',
        email: "l-batch-#{i + 2}-#{SecureRandom.hex(2)}@example.com",
        price_uah: 500
      )
    end

    base = 10.days.from_now.to_date
    30.times do |i|
      create_lesson_via_calendar_ui!(
        student: students[i % 10],
        date: (base + i.days).iso8601,
        start_time: format('%02d:00', 9 + (i % 6)),
        end_time: format('%02d:00', 10 + (i % 6))
      )
    end

    expect(Lesson.where(teacher_id: owner.teacher_profile.id).count).to eq(30)
  end

  it 'tops up balance, cancels with charge, and shows ledger history' do
    lesson = create_lesson_via_calendar_ui!(student:, date: 3.days.from_now.to_date.iso8601)
    top_up_student_via_ui!(student, amount_uah: 2000)
    expect(balance_for(student.reload)).to eq(200_000)

    visit payments_path
    click_button I18n.t('app.payments.tab_balances')
    expect(page).to have_content(student.first_name)

    cancel_lesson_via_ui!(lesson, charge: true)
    expect(lesson.reload).to be_cancelled
    expect(StudentTransaction.transaction_cancellation_charge.where(lesson_id: lesson.id)).to exist
    expect(balance_for(student.reload)).to be < 200_000

    visit student_path(id: student.id, tab: 'payments')
    expect(page).to have_content(/оплат|payment|баланс|грн|₴/i)
    expect(page).not_to have_content(/\bPending\b/)
  end

  it 'charges to negative balance when funds are insufficient' do
    lesson = create_lesson_via_calendar_ui!(student:, date: 4.days.from_now.to_date.iso8601)
    expect(balance_for(student)).to eq(0)

    cancel_lesson_via_ui!(lesson, charge: true)
    expect(balance_for(student.reload)).to be < 0
  end
end
