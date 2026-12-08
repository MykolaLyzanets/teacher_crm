# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'Individual user end-to-end journey', :individual_user, type: :request do
  it 'registers, onboard students/lessons/homework, then settles finance' do
    ensure_uah_currency!

    # 1. Register individual owner
    post user_registration_path, params: {
      user: {
        email: 'journey-solo@example.com',
        password: 'Secret1pass!',
        password_confirmation: 'Secret1pass!',
        full_name: 'Journey Solo'
      },
      workspace_type: 'individual',
      workspace_name: 'Ignored',
      terms: '1'
    }
    expect(response).to redirect_to(dashboard_path)

    owner = User.find_by!(email: 'journey-solo@example.com')
    workspace = owner.workspace
    teacher = owner.teacher_profile
    expect(workspace).to be_individual
    expect(teacher).to be_present
    sign_in owner

    # Teaching catalog
    post teacher_subjects_path(teacher_id: teacher.id), params: { name: 'Math' }, as: :json
    expect(response).to have_http_status(:created)
    subject_record = teacher.taught_subjects.find_by!(name: 'Math')
    post subject_lesson_types_path(subject_id: subject_record.id), params: {
      name: 'Individual',
      kind: 'individual',
      mode: 'individual',
      defaultDurationMinutes: 60,
      priceCents: 50_000
    }, as: :json
    expect(response).to have_http_status(:created)
    lesson_type = subject_record.lesson_types.find_by!(name: 'Individual')

    # 2. Add 10 students
    students = []
    10.times do |i|
      post students_path, params: student_create_params(
        first_name: "Journey#{i + 1}",
        last_name: 'Student',
        email: "journey-student-#{i + 1}@example.com"
      )
      expect(response).to redirect_to(%r{/students/\d+})
      students << StudentProfile.order(:id).last
    end
    expect(students.size).to eq(10)
    expect(students.map(&:teacher_id).uniq).to eq([teacher.id])

    students.each do |student|
      StudentLessonTypePrice.find_or_create_by!(
        workspace:,
        student_profile: student,
        lesson_type:
      ) do |row|
        row.price_cents = 50_000
        row.currency = 'UAH'
      end
    end

    # Top up each student so later charges settle against positive balance
    students.each do |student|
      post payments_student_payment_path, params: {
        student_profile_id: student.id,
        amount_cents: 200_000,
        method: 'cash',
        confirm: true
      }, as: :json
      expect(response).to have_http_status(:ok)
      expect(balance_for(student)).to eq(200_000)
    end

    # 3. Create 30 lessons distributed across students
    base = 20.days.from_now.change(hour: 10, min: 0, sec: 0)
    lessons = []
    30.times do |i|
      student = students[i % 10]
      post lessons_path, params: lesson_json_payload(
        teacher:,
        subject_record:,
        lesson_type:,
        student:,
        date: (base + i.days).to_date.iso8601,
        start_time: '10:00',
        end_time: '11:00',
        priceCents: 50_000
      ), as: :json
      expect(response).to have_http_status(:created), response.body
      lessons << Lesson.order(:id).last
    end
    expect(lessons.size).to eq(30)
    expect(Lesson.where(teacher_id: teacher.id).count).to eq(30)

    # 4. Homework on first completed-bound lesson slot (use first 3 lessons after completing them via past dates)
    past_lessons = []
    3.times do |i|
      student = students[i]
      lesson = create_individual_lesson!(
        teacher:,
        subject_record:,
        lesson_type:,
        student:,
        starts_at: (i + 2).days.ago.change(hour: 15, min: 0, sec: 0),
        price_cents: 50_000
      )
      past_lessons << lesson
      patch outcome_lesson_path(id: lesson.id), params: {
        outcome: 'completed',
        attendance: 'present',
        actualDurationMinutes: 60
      }, as: :json
      expect(response).to have_http_status(:ok)
      expect(lesson.reload).to be_completed
      expect(balance_for(student)).to eq(150_000)

      post homeworks_path, params: {
        lessonId: lesson.id,
        studentIds: [student.id],
        title: "HW #{i + 1}",
        instructions: 'Practice',
        dueDate: 1.week.from_now.to_date.iso8601,
        dueTime: '19:00'
      }, as: :json
      expect(response).to have_http_status(:created)
    end
    expect(Homework.where(teacher_id: teacher.id).count).to eq(3)

    # 5. Cancel one upcoming lesson with charge (student who was not charged in past_lessons)
    cancel_target = lessons.find { |lesson| lesson.students.first == students[5] }
    patch outcome_lesson_path(id: cancel_target.id), params: {
      outcome: 'cancelled',
      attendance: 'absent',
      chargeDecision: 'charge',
      cancellationReasonCode: 'student_late'
    }, as: :json
    expect(response).to have_http_status(:ok)
    cancel_student = cancel_target.students.first
    expect(StudentTransaction.transaction_cancellation_charge.where(lesson_id: cancel_target.id)).to exist
    expect(balance_for(cancel_student)).to eq(150_000)

    # 6. History / ledger for first charged student
    charged_student = students.first
    ledger = Students::ProfileFinance.new(student_profile: charged_student).ledger_entries
    types = ledger.map { |row| row[:type].to_s }
    expect(types).to include('payment', 'lesson_charge')
    expect(ledger.any? { |row| row[:subline].to_s.include?('Pending') }).to be(false)

    # 7. Isolation: foreign workspace untouched
    foreign = create_individual_workspace!(full_name: 'Foreign Journey')
    expect(foreign.student_profiles.count).to eq(0)
    expect(Lesson.where(teacher_id: foreign.owner.teacher_profile.id).count).to eq(0)
    expect(balance_for(charged_student)).to be < 200_000
  end
end
