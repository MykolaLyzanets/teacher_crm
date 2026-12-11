# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'Individual user lessons', :individual_user, type: :request do
  let!(:workspace) { create_individual_workspace!(full_name: 'Lesson Owner') }
  let(:owner) { workspace.owner }
  let(:teacher) { owner.teacher_profile }
  let!(:subject_record) { create(:subject, workspace:, teacher_profile: teacher, name: 'Math') }
  let!(:lesson_type) { create(:lesson_type, subject: subject_record, name: 'Individual', mode: :individual) }
  let!(:student) { create_individual_student!(workspace:, teacher:, index: 1) }

  before do
    ensure_uah_currency!
    sign_in owner
  end

  it 'creates a lesson for the assigned student' do
    date = 3.days.from_now.to_date.iso8601

    expect do
      post lessons_path, params: lesson_json_payload(
        teacher:,
        subject_record:,
        lesson_type:,
        student:,
        date:,
        priceCents: 45_000
      ), as: :json
    end.to change(Lesson, :count).by(1)

    expect(response).to have_http_status(:created)
    lesson = Lesson.order(:id).last
    expect(lesson.teacher_profile).to eq(teacher)
    expect(lesson.students).to contain_exactly(student)
    expect(lesson.price_cents).to eq(45_000)
    expect(lesson).to be_confirmed
  end

  it 'rejects lesson with end before start' do
    date = 3.days.from_now.to_date.iso8601

    expect do
      post lessons_path, params: lesson_json_payload(
        teacher:,
        subject_record:,
        lesson_type:,
        student:,
        date:,
        start_time: '11:00',
        end_time: '10:00'
      ), as: :json
    end.not_to change(Lesson, :count)

    expect(response).to have_http_status(:unprocessable_entity)
  end

  it 'updates lesson notes and time' do
    starts = 4.days.from_now.change(min: 0, sec: 0)
    lesson = create_individual_lesson!(
      teacher:, subject_record:, lesson_type:, student:, starts_at: starts, price_cents: 40_000
    )
    new_date = (starts + 1.day).to_date.iso8601

    patch lesson_path(id: lesson.id), params: {
      teacherId: teacher.id,
      subjectId: subject_record.id,
      lessonTypeId: lesson_type.id,
      studentIds: [student.id],
      date: new_date,
      startTime: '12:00',
      endTime: '13:00',
      location: 'online',
      notes: 'Bring workbook'
    }, as: :json

    expect(response).to have_http_status(:ok)
    lesson.reload
    expect(lesson.notes).to eq('Bring workbook')
    expect(lesson.starts_at.in_time_zone(teacher.time_zone).strftime('%H:%M')).to eq('12:00')
  end

  it 'completes a lesson and charges the student once' do
    starts = 2.days.ago.change(min: 0, sec: 0)
    lesson = create_individual_lesson!(
      teacher:, subject_record:, lesson_type:, student:, starts_at: starts, price_cents: 50_000
    )

    patch outcome_lesson_path(id: lesson.id), params: {
      outcome: 'completed',
      attendance: 'present',
      actualDurationMinutes: 60
    }, as: :json

    expect(response).to have_http_status(:ok)
    lesson.reload
    expect(lesson).to be_completed
    expect(lesson.charged_cents).to eq(50_000)
    expect(balance_for(student)).to eq(-50_000)

    expect do
      patch outcome_lesson_path(id: lesson.id), params: {
        outcome: 'completed',
        attendance: 'present',
        actualDurationMinutes: 60
      }, as: :json
    end.not_to change(StudentTransaction.transaction_lesson_charge.where(lesson_id: lesson.id), :count)

    expect(balance_for(student)).to eq(-50_000)
  end

  it 'cancels with charge and records cancellation transaction' do
    starts = 1.day.from_now.change(min: 0, sec: 0)
    lesson = create_individual_lesson!(
      teacher:, subject_record:, lesson_type:, student:, starts_at: starts, price_cents: 50_000
    )

    patch outcome_lesson_path(id: lesson.id), params: {
      outcome: 'cancelled',
      attendance: 'absent',
      chargeDecision: 'charge',
      cancellationReasonCode: 'student_late'
    }, as: :json

    expect(response).to have_http_status(:ok)
    lesson.reload
    expect(lesson).to be_cancelled
    charge = StudentTransaction.transaction_cancellation_charge.find_by!(lesson_id: lesson.id, student_profile: student)
    expect(charge.amount_cents).to eq(-50_000)
    expect(balance_for(student)).to eq(-50_000)
  end

  it 'cancels without charge when decision is no_charge' do
    starts = 1.day.from_now.change(min: 0, sec: 0)
    lesson = create_individual_lesson!(
      teacher:, subject_record:, lesson_type:, student:, starts_at: starts, price_cents: 50_000
    )

    patch outcome_lesson_path(id: lesson.id), params: {
      outcome: 'cancelled',
      attendance: 'excused',
      chargeDecision: 'no_charge',
      cancellationReasonCode: 'student_advance'
    }, as: :json

    expect(response).to have_http_status(:ok)
    expect(StudentTransaction.transaction_cancellation_charge.where(lesson_id: lesson.id)).to be_empty
    expect(balance_for(student)).to eq(0)
  end

  it 'creates 30 lessons distributed across students' do
    students = Array.new(5) { |i| create_individual_student!(workspace:, teacher:, index: i + 2) }
    base = 10.days.from_now.change(hour: 10, min: 0, sec: 0)

    expect do
      30.times do |i|
        create_individual_lesson!(
          teacher:,
          subject_record:,
          lesson_type:,
          student: students[i % students.size],
          starts_at: base + i.days,
          price_cents: 30_000 + ((i % 3) * 1_000)
        )
      end
    end.to change(Lesson, :count).by(30)

    expect(Lesson.where(teacher_id: teacher.id).count).to eq(30)
    students.each do |profile|
      expect(profile.lessons.count).to eq(6)
    end
  end

  it 'hides teacher filter and column on lessons index for solo teacher' do
    create_individual_lesson!(
      teacher:,
      subject_record:,
      lesson_type:,
      student:,
      starts_at: 2.days.from_now.change(hour: 10, min: 0, sec: 0)
    )

    get lessons_path
    expect(response).to have_http_status(:ok)
    expect(response.body).not_to include('data-lessons-target="teacher"')
    expect(response.body).to include('lessons-page__table--no-teacher')
  end

  it 'shows payment in lesson details without school-admin-only badge' do
    lesson = create_individual_lesson!(
      teacher:,
      subject_record:,
      lesson_type:,
      student:,
      starts_at: 2.days.from_now.change(hour: 10, min: 0, sec: 0),
      price_cents: 20_000
    )

    get lesson_path(id: lesson.id), headers: { 'Turbo-Frame' => 'lesson_details' }

    expect(response).to have_http_status(:ok)
    expect(response.body).to include(I18n.t('app.lessons.payment'))
    expect(response.body).not_to include(I18n.t('app.lessons.admin_only'))
  end

  it 'cannot complete a lesson from another workspace' do
    foreign = create_individual_workspace!(full_name: 'Foreign Owner')
    foreign_teacher = foreign.owner.teacher_profile
    foreign_subject = create(:subject, workspace: foreign, teacher_profile: foreign_teacher)
    foreign_type = create(:lesson_type, subject: foreign_subject)
    foreign_student = create_individual_student!(workspace: foreign, teacher: foreign_teacher, index: 1)
    foreign_lesson = create_individual_lesson!(
      teacher: foreign_teacher,
      subject_record: foreign_subject,
      lesson_type: foreign_type,
      student: foreign_student,
      starts_at: 2.days.ago.change(hour: 10, min: 0, sec: 0),
      price_cents: 20_000
    )

    patch outcome_lesson_path(id: foreign_lesson.id), params: {
      outcome: 'completed',
      attendance: 'present',
      actualDurationMinutes: 60
    }, as: :json

    expect(response).to have_http_status(:not_found).or have_http_status(:forbidden)
    expect(foreign_lesson.reload).to be_confirmed
  end
end
