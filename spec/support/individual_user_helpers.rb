# frozen_string_literal: true

module IndividualUserHelpers
  def ensure_uah_currency!
    Currency.where(default: true).where.not(code: 'UAH').find_each { |row| row.update!(default: false) }
    Finance::FinanceHelper.ensure_uah_currency!
  end

  def create_individual_workspace!(full_name: 'Solo Teacher')
    create(:workspace, :individual, name: full_name, owner: create(:user, :owner, full_name:))
  end

  def individual_graph(workspace: nil)
    workspace ||= create_individual_workspace!
    owner = workspace.owner
    teacher = owner.teacher_profile
    subject_record = create(:subject, workspace:, teacher_profile: teacher, name: 'Math')
    lesson_type = create(:lesson_type, subject: subject_record, name: 'Individual', mode: :individual, price_cents: 50_000)
    [workspace, owner, teacher, subject_record, lesson_type]
  end

  def create_individual_student!(workspace:, teacher:, index:, **attrs)
    create(
      :student_profile,
      workspace:,
      teacher_profile: teacher,
      first_name: attrs[:first_name] || "Student#{index}",
      last_name: attrs[:last_name] || 'Test',
      status: attrs[:status] || :active
    ).tap do |student|
      next if attrs[:price_cents].blank?

      StudentLessonTypePrice.create!(
        workspace:,
        student_profile: student,
        lesson_type: attrs.fetch(:lesson_type),
        price_cents: attrs[:price_cents],
        currency: 'UAH'
      )
    end
  end

  def create_individual_lesson!(teacher:, subject_record:, lesson_type:, student:, starts_at:, price_cents: 50_000, **attrs)
    create(
      :lesson,
      teacher:,
      subject: subject_record,
      lesson_type:,
      students: [student],
      with_student: false,
      starts_at:,
      ends_at: starts_at + 1.hour,
      price_cents:,
      status: attrs[:status] || :confirmed,
      location: attrs[:location] || :online
    )
  end

  def student_create_params(first_name:, last_name:, email:, **extra)
    {
      first_name:,
      last_name:,
      email:,
      status: 'active',
      learner_type: 'adult'
    }.merge(extra)
  end

  def lesson_json_payload(teacher:, subject_record:, lesson_type:, student:, date:, start_time: '10:00', end_time: '11:00', **extra)
    {
      teacherId: teacher.id,
      subjectId: subject_record.id,
      lessonTypeId: lesson_type.id,
      studentIds: [student.id],
      date:,
      startTime: start_time,
      endTime: end_time,
      location: 'online',
      priceCents: 50_000,
      currency: 'UAH'
    }.merge(extra)
  end

  def balance_for(student)
    Finance::StudentBalance.new(student_profile: student).balance_cents
  end

  def complete_lesson!(lesson, actor:, attendance: 'present')
    patch outcome_lesson_path(id: lesson.id), params: {
      outcome: 'completed',
      attendance:,
      actualDurationMinutes: 60
    }, as: :json
  end

  def cancel_lesson_with_charge!(lesson, attendance: 'absent')
    patch outcome_lesson_path(id: lesson.id), params: {
      outcome: 'cancelled',
      attendance:,
      chargeDecision: 'charge',
      cancellationReasonCode: 'student_late'
    }, as: :json
  end
end

RSpec.configure do |config|
  config.include IndividualUserHelpers, :individual_user
end
