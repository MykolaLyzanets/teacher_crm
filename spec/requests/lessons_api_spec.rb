# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'Lesson scheduling API' do
  def graph(mode: :individual, workspace: create(:workspace))
    teacher = create(:teacher_profile, workspace:)
    subject_record = create(:subject, teacher_profile: teacher)
    traits = mode == :group ? %i[group] : []
    lesson_type = create(:lesson_type, *traits, subject: subject_record)
    student = create(:student_profile, workspace:)
    [workspace, teacher, subject_record, lesson_type, student]
  end

  def lesson_payload(teacher, subject_record, lesson_type, student, **extra)
    {
      teacherId: teacher.id,
      subjectId: subject_record.id,
      lessonTypeId: lesson_type.id,
      studentIds: [student.id],
      date: '2026-09-05',
      startTime: '10:00',
      endTime: '11:00',
      location: 'online',
      meetingLink: 'https://meet.example.com/lesson',
      notes: 'Bring workbook',
      priceCents: 1500,
      currency: 'UAH'
    }.merge(extra)
  end

  it 'lists active subjects for a teacher' do
    workspace, teacher, subject_record, = graph
    create(:subject, teacher_profile: teacher, name: 'Hidden', is_active: false)
    sign_in workspace.owner

    get teacher_subjects_path(teacher_id: teacher.id)

    expect(response).to have_http_status(:ok)
    expect(response.parsed_body).to contain_exactly(
      hash_including(
        'id' => subject_record.id,
        'name' => subject_record.name,
        'isActive' => true
      )
    )
    expect(response.parsed_body.first['lessonTypes']).to be_present
  end

  it 'lists active lesson types for a subject' do
    workspace, _teacher, subject_record, lesson_type, = graph
    create(:lesson_type, subject: subject_record, name: 'Archived', is_active: false)
    sign_in workspace.owner

    get subject_lesson_types_path(subject_id: subject_record.id)

    expect(response).to have_http_status(:ok)
    expect(response.parsed_body).to contain_exactly(
      hash_including(
        'id' => lesson_type.id,
        'name' => lesson_type.name,
        'kind' => 'individual',
        'mode' => 'individual',
        'defaultDurationMinutes' => 60
      )
    )
  end

  it 'creates a lesson and returns catalog JSON' do
    workspace, teacher, subject_record, lesson_type, student = graph
    sign_in workspace.owner

    expect do
      post lessons_path, params: lesson_payload(teacher, subject_record, lesson_type, student), as: :json
    end.to change(Lesson, :count).by(1)

    expect(response).to have_http_status(:created)
    expect(response.parsed_body).to include(
      'teacherId' => teacher.id,
      'subjectId' => subject_record.id,
      'lessonTypeId' => lesson_type.id,
      'studentIds' => [student.id],
      'date' => '2026-09-05',
      'startTime' => '10:00',
      'endTime' => '11:00',
      'priceCents' => 1500,
      'currency' => 'UAH',
      'meetingLink' => 'https://meet.example.com/lesson'
    )
  end

  it 'updates a lesson' do
    workspace, teacher, subject_record, lesson_type, student = graph
    lesson = create(
      :lesson,
      teacher:,
      subject: subject_record,
      lesson_type:,
      students: [student],
      with_student: false,
      notes: 'Old note'
    )
    sign_in workspace.owner

    patch lesson_path(id: lesson.id), params: {
      teacherId: teacher.id,
      subjectId: subject_record.id,
      lessonTypeId: lesson_type.id,
      studentIds: [student.id],
      date: '2026-09-06',
      startTime: '12:00',
      endTime: '13:00',
      notes: 'Updated note'
    }, as: :json

    expect(response).to have_http_status(:ok)
    expect(response.parsed_body['notes']).to eq('Updated note')
    expect(response.parsed_body['date']).to eq('2026-09-06')
    expect(response.parsed_body['startTime']).to eq('12:00')
    expect(lesson.reload.notes).to eq('Updated note')
  end

  it 'creates a weekly series of lessons' do
    workspace, teacher, subject_record, lesson_type, student = graph
    sign_in workspace.owner

    expect do
      post lessons_path, params: lesson_payload(
        teacher, subject_record, lesson_type, student,
        repeat: 'weekly',
        repeatEnd: '2026-09-19'
      ), as: :json
    end.to change(Lesson, :count).by(3)

    expect(response).to have_http_status(:created)
    expect(response.parsed_body['lessons'].size).to eq(3)
    expect(response.parsed_body['lessons'].pluck('date'))
      .to eq(%w[2026-09-05 2026-09-12 2026-09-19])
  end

  it 'skips conflicting repeated lessons' do
    workspace, teacher, subject_record, lesson_type, student = graph
    create(
      :lesson,
      teacher:,
      subject: subject_record,
      lesson_type:,
      students: [student],
      starts_at: teacher.time_zone.local(2026, 9, 12, 10, 0, 0),
      ends_at: teacher.time_zone.local(2026, 9, 12, 11, 0, 0),
      with_student: false
    )
    sign_in workspace.owner

    post lessons_path, params: lesson_payload(
      teacher, subject_record, lesson_type, student,
      repeat: 'weekly',
      repeatEnd: '2026-09-19',
      skipConflicts: true
    ), as: :json

    expect(response).to have_http_status(:created)
    expect(response.parsed_body['lessons'].size).to eq(2)
    expect(response.parsed_body['skippedDates']).to eq(%w[2026-09-12])
  end

  it 'lets an owner override a scheduling conflict' do
    workspace, teacher, subject_record, lesson_type, student = graph
    create(
      :lesson,
      teacher:,
      subject: subject_record,
      lesson_type:,
      students: [student],
      starts_at: teacher.time_zone.local(2026, 9, 5, 10, 0, 0),
      ends_at: teacher.time_zone.local(2026, 9, 5, 11, 0, 0),
      with_student: false
    )
    sign_in workspace.owner

    expect do
      post lessons_path, params: lesson_payload(
        teacher, subject_record, lesson_type, student,
        overrideConflict: true,
        overrideReason: 'One-off cover'
      ), as: :json
    end.to change(Lesson, :count).by(1)

    expect(response).to have_http_status(:created)
    expect(Lesson.order(:id).last.allow_overlap).to be(true)
  end

  it 'does not let a regular teacher create a lesson' do
    _, teacher, subject_record, lesson_type, student = graph
    sign_in teacher.user

    expect do
      post lessons_path, params: lesson_payload(teacher, subject_record, lesson_type, student), as: :json
    end.not_to change(Lesson, :count)

    expect(response).to have_http_status(:forbidden)
  end

  it 'lets a senior teacher create a lesson' do
    _, teacher, subject_record, lesson_type, student = graph
    teacher.update!(senior_teacher: true)
    sign_in teacher.user

    expect do
      post lessons_path, params: lesson_payload(teacher, subject_record, lesson_type, student), as: :json
    end.to change(Lesson, :count).by(1)

    expect(response).to have_http_status(:created)
  end

  it 'does not let a regular teacher override a scheduling conflict' do
    _workspace, teacher, subject_record, lesson_type, student = graph
    create(
      :lesson,
      teacher:,
      subject: subject_record,
      lesson_type:,
      students: [student],
      starts_at: teacher.time_zone.local(2026, 9, 5, 10, 0, 0),
      ends_at: teacher.time_zone.local(2026, 9, 5, 11, 0, 0),
      with_student: false
    )
    sign_in teacher.user

    expect do
      post lessons_path, params: lesson_payload(
        teacher, subject_record, lesson_type, student,
        overrideConflict: true,
        overrideReason: 'Please'
      ), as: :json
    end.not_to change(Lesson, :count)

    expect(response).to have_http_status(:forbidden)
  end

  it 'lets a senior teacher override a scheduling conflict' do
    _workspace, teacher, subject_record, lesson_type, student = graph
    teacher.update!(senior_teacher: true)
    create(
      :lesson,
      teacher:,
      subject: subject_record,
      lesson_type:,
      students: [student],
      starts_at: teacher.time_zone.local(2026, 9, 5, 10, 0, 0),
      ends_at: teacher.time_zone.local(2026, 9, 5, 11, 0, 0),
      with_student: false
    )
    sign_in teacher.user

    expect do
      post lessons_path, params: lesson_payload(
        teacher, subject_record, lesson_type, student,
        date: '2026-09-05',
        startTime: '10:00',
        endTime: '11:00',
        overrideConflict: true,
        overrideReason: 'Team decision'
      ), as: :json
    end.to change(Lesson, :count).by(1)

    expect(response).to have_http_status(:created)
  end

  it 'records a completed lesson outcome' do
    workspace, teacher, subject_record, lesson_type, student = graph
    lesson = create(
      :lesson,
      teacher:,
      subject: subject_record,
      lesson_type:,
      students: [student],
      with_student: false,
      price_cents: 1500,
      currency: 'UAH'
    )
    sign_in workspace.owner

    patch outcome_lesson_path(id: lesson.id), params: {
      outcome: 'completed',
      attendance: 'present',
      actualDurationMinutes: 50,
      teacherNote: 'Covered homework'
    }, as: :json

    expect(response).to have_http_status(:ok)
    expect(response.parsed_body).to include(
      'status' => 'completed',
      'attendance' => 'present',
      'actualDurationMinutes' => 50,
      'teacherNote' => 'Covered homework',
      'chargeDecision' => 'charge',
      'chargedCents' => 1500
    )
    expect(lesson.reload).to be_completed
  end

  describe 'group lesson completion charging via JSON' do
    def prepare_group_lesson(prices: [30_000, 30_000])
      workspace, teacher, subject_record, lesson_type = graph(mode: :group)
      students = create_list(:student_profile, prices.size, workspace:, teacher_profile: teacher)
      students.zip(prices).each do |profile, cents|
        StudentLessonTypePrice.create!(
          workspace:,
          student_profile: profile,
          lesson_type:,
          price_cents: cents,
          currency: 'UAH'
        )
      end
      lesson = create(
        :lesson,
        teacher:,
        subject: subject_record,
        lesson_type:,
        students:,
        with_student: false,
        price_cents: nil
      )
      sign_in workspace.owner
      [lesson, *students]
    end

    def charge_for(lesson, student)
      StudentTransaction.transaction_lesson_charge.find_by(lesson_id: lesson.id, student_profile: student)
    end

    {
      %w[attended excused] => { total: 30_000, charged: [0], skipped: [1] },
      %w[excused attended] => { total: 30_000, charged: [1], skipped: [0] },
      %w[late excused] => { total: 30_000, charged: [0], skipped: [1] },
      %w[absent excused] => { total: 30_000, charged: [0], skipped: [1] },
      %w[excused late] => { total: 30_000, charged: [1], skipped: [0] },
      %w[excused absent] => { total: 30_000, charged: [1], skipped: [0] },
      %w[excused excused] => { total: 0, charged: [], skipped: [0, 1] },
      %w[attended attended] => { total: 60_000, charged: [0, 1], skipped: [] },
      %w[present late] => { total: 60_000, charged: [0, 1], skipped: [] },
      %w[absent present] => { total: 60_000, charged: [0, 1], skipped: [] }
    }.each do |(left, right), expectation|
      it "JSON complete #{left}/#{right} charges #{expectation[:total]}" do
        lesson, first, second = prepare_group_lesson
        students = [first, second]

        patch outcome_lesson_path(id: lesson.id), params: {
          outcome: 'completed',
          attendance: 'attended',
          actualDurationMinutes: 60,
          studentAttendances: {
            first.id.to_s => left,
            second.id.to_s => right
          }
        }, as: :json

        expect(response).to have_http_status(:ok)
        expect(response.parsed_body['chargedCents']).to eq(expectation[:total])
        expectation[:charged].each do |index|
          expect(charge_for(lesson, students[index]).amount_cents).to eq(-30_000)
        end
        expectation[:skipped].each do |index|
          expect(charge_for(lesson, students[index])).to be_nil
        end
      end
    end

    it 'JSON complete with different personal prices charges only billable student amount' do
      lesson, first, second = prepare_group_lesson(prices: [20_000, 15_000])

      patch outcome_lesson_path(id: lesson.id), params: {
        outcome: 'completed',
        attendance: 'attended',
        actualDurationMinutes: 60,
        studentAttendances: {
          first.id.to_s => 'excused',
          second.id.to_s => 'present'
        }
      }, as: :json

      expect(response).to have_http_status(:ok)
      expect(response.parsed_body['chargedCents']).to eq(15_000)
      expect(charge_for(lesson, first)).to be_nil
      expect(charge_for(lesson, second).amount_cents).to eq(-15_000)
    end
  end

  describe 'group lesson cancellation charging via JSON' do
    def prepare_group_cancel_lesson(prices: [30_000, 30_000])
      workspace, teacher, subject_record, lesson_type = graph(mode: :group)
      students = create_list(:student_profile, prices.size, workspace:, teacher_profile: teacher)
      students.zip(prices).each do |profile, cents|
        StudentLessonTypePrice.create!(
          workspace:,
          student_profile: profile,
          lesson_type:,
          price_cents: cents,
          currency: 'UAH'
        )
      end
      lesson = create(
        :lesson,
        teacher:,
        subject: subject_record,
        lesson_type:,
        students:,
        with_student: false,
        price_cents: nil
      )
      sign_in workspace.owner
      [lesson, *students]
    end

    def cancellation_charge(lesson, student)
      StudentTransaction.transaction_cancellation_charge.find_by(lesson_id: lesson.id, student_profile: student)
    end

    {
      %w[excused absent] => { total: 30_000, charged: [1], skipped: [0] },
      %w[absent excused] => { total: 30_000, charged: [0], skipped: [1] },
      %w[excused excused] => { total: 0, charged: [], skipped: [0, 1] },
      %w[absent absent] => { total: 60_000, charged: [0, 1], skipped: [] },
      %w[present excused] => { total: 30_000, charged: [0], skipped: [1] },
      %w[late excused] => { total: 30_000, charged: [0], skipped: [1] }
    }.each do |(left, right), expectation|
      it "JSON cancel #{left}/#{right} charges #{expectation[:total]}" do
        lesson, first, second = prepare_group_cancel_lesson
        students = [first, second]

        patch outcome_lesson_path(id: lesson.id), params: {
          outcome: 'cancelled',
          reasonCode: 'student_no_show',
          chargeDecision: 'charge',
          studentAttendances: {
            first.id.to_s => left,
            second.id.to_s => right
          }
        }, as: :json

        expect(response).to have_http_status(:ok)
        expect(response.parsed_body['chargedCents']).to eq(expectation[:total])
        expectation[:charged].each do |index|
          expect(cancellation_charge(lesson, students[index]).amount_cents).to eq(-30_000)
        end
        expectation[:skipped].each do |index|
          expect(cancellation_charge(lesson, students[index])).to be_nil
        end
      end
    end

    it 'JSON cancel does not charge skipped student when UI says no charge (reported bug)' do
      lesson, first, second = prepare_group_cancel_lesson

      patch outcome_lesson_path(id: lesson.id), params: {
        outcome: 'cancelled',
        reasonCode: 'student_no_show',
        chargeDecision: 'charge',
        studentAttendances: {
          first.id.to_s => 'excused',
          second.id.to_s => 'absent'
        }
      }, as: :json

      expect(response).to have_http_status(:ok)
      expect(response.parsed_body['chargedCents']).to eq(30_000)
      expect(cancellation_charge(lesson, first)).to be_nil
      expect(cancellation_charge(lesson, second).amount_cents).to eq(-30_000)
      expect(Finance::StudentBalance.new(student_profile: first).balance_cents).to eq(0)
      expect(Finance::StudentBalance.new(student_profile: second).balance_cents).to eq(-30_000)
    end

    it 'JSON cancel with no_charge skips everyone even if attendances are billable' do
      lesson, first, second = prepare_group_cancel_lesson

      patch outcome_lesson_path(id: lesson.id), params: {
        outcome: 'cancelled',
        reasonCode: 'teacher_cancelled',
        chargeDecision: 'no_charge',
        studentAttendances: {
          first.id.to_s => 'absent',
          second.id.to_s => 'absent'
        }
      }, as: :json

      expect(response).to have_http_status(:ok)
      expect(response.parsed_body['chargedCents']).to eq(0)
      expect(StudentTransaction.where(lesson_id: lesson.id)).to be_empty
    end
  end

  it 'cancels a lesson with a reason' do
    workspace, teacher, subject_record, lesson_type, student = graph
    lesson = create(
      :lesson,
      teacher:,
      subject: subject_record,
      lesson_type:,
      students: [student],
      with_student: false
    )
    sign_in workspace.owner

    patch outcome_lesson_path(id: lesson.id), params: {
      outcome: 'cancelled',
      notes: 'Student was ill'
    }, as: :json

    expect(response).to have_http_status(:ok)
    expect(response.parsed_body).to include('status' => 'cancelled', 'notes' => 'Student was ill')
    expect(lesson.reload).to be_cancelled
    expect(lesson.notes).to eq('Student was ill')
  end

  it 'deletes a lesson' do
    workspace, teacher, subject_record, lesson_type, student = graph
    lesson = create(
      :lesson,
      teacher:,
      subject: subject_record,
      lesson_type:,
      students: [student],
      with_student: false
    )
    sign_in workspace.owner

    expect do
      delete lesson_path(id: lesson.id), as: :json
    end.to change(Lesson, :count).by(-1)

    expect(response).to have_http_status(:no_content)
    expect(Lesson.find_by(id: lesson.id)).to be_nil
    expect(student.reload.lessons).to be_empty
  end

  it 'does not let a teacher delete another teacher lesson' do
    workspace, teacher, subject_record, lesson_type, student = graph
    lesson = create(
      :lesson,
      teacher:,
      subject: subject_record,
      lesson_type:,
      students: [student],
      with_student: false
    )
    other = create(:teacher_profile, workspace:, senior_teacher: true)
    sign_in other.user

    delete lesson_path(id: lesson.id), as: :json

    expect(response).to have_http_status(:not_found)
    expect(lesson.reload).to be_confirmed
  end

  it 'does not let a teacher record another teacher outcome' do
    workspace, teacher, subject_record, lesson_type, student = graph
    lesson = create(
      :lesson,
      teacher:,
      subject: subject_record,
      lesson_type:,
      students: [student],
      with_student: false
    )
    other = create(:teacher_profile, workspace:)
    sign_in other.user

    patch outcome_lesson_path(id: lesson.id), params: {
      outcome: 'completed',
      attendance: 'present'
    }, as: :json

    expect(response).to have_http_status(:not_found)
    expect(lesson.reload).to be_confirmed
  end

  it 'does not let a teacher create a lesson for another teacher' do
    workspace, teacher, subject_record, lesson_type, student = graph
    other = create(:teacher_profile, workspace:, senior_teacher: true)
    sign_in other.user

    post lessons_path, params: lesson_payload(teacher, subject_record, lesson_type, student), as: :json

    expect(response).to have_http_status(:not_found)
    expect(Lesson.count).to eq(0)
  end

  it 'does not leak subjects from another workspace' do
    _workspace, teacher, = graph
    other_workspace = create(:workspace)
    sign_in other_workspace.owner

    get teacher_subjects_path(teacher_id: teacher.id)

    expect(response).to have_http_status(:not_found)
  end

  it 'shows the cancel reason on the cancelled status badge' do
    workspace, teacher, subject_record, lesson_type, student = graph
    reason = I18n.t('app.lessons.cancelled_student_paused')
    create(
      :lesson,
      teacher:,
      subject: subject_record,
      lesson_type:,
      students: [student],
      with_student: false,
      status: :cancelled,
      notes: reason
    )
    sign_in workspace.owner

    get lessons_path

    expect(response).to have_http_status(:ok)
    expect(response.body).to include("data-cancel-reason=\"#{reason}\"")
  end

  it 'hides the teacher filter and column for a single-teacher workspace' do
    workspace, teacher, subject_record, lesson_type, student = graph
    create(
      :lesson,
      teacher:,
      subject: subject_record,
      lesson_type:,
      students: [student],
      with_student: false
    )
    sign_in workspace.owner

    get lessons_path

    expect(response).to have_http_status(:ok)
    expect(response.body).not_to include('data-lessons-target="teacher"')
    expect(response.body).to include('lessons-page__table--no-teacher')
  end

  it 'shows the teacher filter and column when multiple teachers exist' do
    workspace, = graph
    create(:teacher_profile, workspace:)
    sign_in workspace.owner

    get lessons_path

    expect(response).to have_http_status(:ok)
    expect(response.body).to include('data-lessons-target="teacher"')
    expect(response.body).not_to include('lessons-page__table--no-teacher')
  end

  it 'lists lessons with newer ones first' do
    workspace, teacher, subject_record, lesson_type, student = graph
    older = create(
      :lesson,
      teacher:,
      subject: subject_record,
      lesson_type:,
      students: [student],
      with_student: false,
      starts_at: 2.days.ago,
      ends_at: 2.days.ago + 1.hour
    )
    newer = create(
      :lesson,
      teacher:,
      subject: subject_record,
      lesson_type:,
      students: [student],
      with_student: false,
      starts_at: 1.hour.from_now,
      ends_at: 2.hours.from_now
    )
    sign_in workspace.owner

    get lessons_path

    expect(response).to have_http_status(:ok)
    older_date = older.starts_at.in_time_zone(teacher.time_zone).to_date.iso8601
    newer_date = newer.starts_at.in_time_zone(teacher.time_zone).to_date.iso8601
    expect(response.body.index(%(data-date="#{newer_date}"))).to be < response.body.index(%(data-date="#{older_date}"))
  end

  it 'lists a past confirmed lesson as outcome required' do
    workspace, teacher, subject_record, lesson_type, student = graph
    lesson = create(
      :lesson,
      teacher:,
      subject: subject_record,
      lesson_type:,
      students: [student],
      with_student: false,
      starts_at: 2.hours.ago,
      ends_at: 1.hour.ago
    )
    sign_in workspace.owner

    get lessons_path

    expect(response).to have_http_status(:ok)
    expect(response.body).to include('data-tab="outcome_required"')
    expect(response.body).to include(I18n.t('app.lessons.tab_outcome_required'))
    expect(response.body).to include(I18n.t('app.lessons.complete_lesson'))
    expect(response.body).to include(I18n.t('app.lessons.student_absent'))
    expect(response.body).to include(complete_dialog_lesson_path(lesson))
    expect(response.body).not_to include('data-lessons-target="drawer"')
    expect(response.body).not_to include('data-lessons-target="confirm"')
  end

  it 'lists an in-progress lesson as completable' do
    workspace, teacher, subject_record, lesson_type, student = graph
    lesson = create(
      :lesson,
      teacher:,
      subject: subject_record,
      lesson_type:,
      students: [student],
      with_student: false,
      starts_at: 10.minutes.ago,
      ends_at: 50.minutes.from_now
    )
    sign_in workspace.owner

    get lessons_path

    expect(response).to have_http_status(:ok)
    expect(response.body).to include('data-tab="in_progress"')
    expect(response.body).to include(I18n.t('app.lessons.tab_in_progress'))
    expect(response.body).to include(I18n.t('app.lessons.complete_lesson'))
    expect(response.body).to include(I18n.t('app.lessons.student_absent'))
    expect(response.body).to include(complete_dialog_lesson_path(lesson))
  end

  it 'opens the complete dialog for an in-progress lesson' do
    workspace, teacher, subject_record, lesson_type, student = graph
    lesson = create(
      :lesson,
      teacher:,
      subject: subject_record,
      lesson_type:,
      students: [student],
      with_student: false,
      starts_at: 10.minutes.ago,
      ends_at: 50.minutes.from_now
    )
    sign_in workspace.owner

    get complete_dialog_lesson_path(id: lesson.id), headers: { 'Turbo-Frame' => 'lesson_dialog' }

    expect(response).to have_http_status(:ok)
    expect(response.body).to include('turbo-frame id="lesson_dialog"')
    expect(response.body).to include(I18n.t('app.lessons.complete_text'))
  end

  it 'shows confirm outcome while the lesson is in progress' do
    workspace, teacher, subject_record, lesson_type, student = graph
    lesson = create(
      :lesson,
      teacher:,
      subject: subject_record,
      lesson_type:,
      students: [student],
      with_student: false,
      starts_at: 10.minutes.ago,
      ends_at: 50.minutes.from_now
    )
    sign_in workspace.owner

    get lesson_path(id: lesson.id), headers: { 'Turbo-Frame' => 'lesson_details' }

    expect(response).to have_http_status(:ok)
    expect(response.body).to include(I18n.t('app.lessons.confirm_lesson_outcome'))
  end

  it 'shows per-student payment details on a completed group lesson card' do
    Currency.find_or_create_by!(code: 'UAH') do |currency|
      currency.name = 'Ukrainian hryvnia'
      currency.symbol = '₴'
      currency.subunit_to_unit = 100
      currency.active = true
      currency[:default] = true
    end
    workspace, teacher, subject_record, lesson_type = graph(mode: :group)
    first = create(:student_profile, workspace:, teacher_profile: teacher, first_name: 'Test', last_name: 'Group')
    second = create(:student_profile, workspace:, teacher_profile: teacher, first_name: 'Test', last_name: 'New')
    [first, second].each do |profile|
      StudentLessonTypePrice.create!(
        workspace:,
        student_profile: profile,
        lesson_type:,
        price_cents: 30_000,
        currency: 'UAH'
      )
    end
    Finance::AddStudentPayment.new(
      workspace:,
      student_profile: first,
      created_by: workspace.owner,
      amount_cents: 40_000,
      method: :cash,
      confirm: true
    ).save
    lesson = create(
      :lesson,
      teacher:,
      subject: subject_record,
      lesson_type:,
      students: [first, second],
      with_student: false,
      price_cents: nil,
      starts_at: 2.hours.ago,
      ends_at: 1.hour.ago
    )
    sign_in workspace.owner

    patch outcome_lesson_path(id: lesson.id), params: {
      outcome: 'completed',
      attendance: 'present',
      actualDurationMinutes: 60,
      allowNegativeBalance: true,
      studentAttendances: {
        first.id.to_s => 'present',
        second.id.to_s => 'present'
      }
    }, as: :json
    expect(response).to have_http_status(:ok)

    get lesson_path(id: lesson.id), headers: { 'Turbo-Frame' => 'lesson_details' }

    expect(response).to have_http_status(:ok)
    expect(response.body).to include(first.display_label)
    expect(response.body).to include(second.display_label)
    expect(response.body).to include(I18n.t('app.lessons.balance_credit', amount: '₴100'))
    expect(response.body).to include(I18n.t('app.lessons.balance_due', amount: '₴300'))
    expect(response.body).to include(I18n.t('app.lessons.paid_from_balance'))
  end

  it 'does not open the complete dialog for a future lesson' do
    workspace, teacher, subject_record, lesson_type, student = graph
    lesson = create(
      :lesson,
      teacher:,
      subject: subject_record,
      lesson_type:,
      students: [student],
      with_student: false,
      starts_at: 2.hours.from_now,
      ends_at: 3.hours.from_now
    )
    sign_in workspace.owner

    get complete_dialog_lesson_path(id: lesson.id), headers: { 'Turbo-Frame' => 'lesson_dialog' }

    expect(response).to redirect_to(lesson_path(lesson))
    expect(flash[:alert]).to eq(I18n.t('app.lessons.outcome_not_ready'))
  end

  it 'opens lesson details through a turbo frame' do
    workspace, teacher, subject_record, lesson_type, student = graph
    zone = teacher.time_zone
    lesson = create(
      :lesson,
      teacher:,
      subject: subject_record,
      lesson_type:,
      students: [student],
      with_student: false,
      starts_at: zone.now + 2.days,
      ends_at: zone.now + 2.days + 1.hour
    )
    sign_in workspace.owner

    get lesson_path(id: lesson.id), headers: { 'Turbo-Frame' => 'lesson_details' }

    expect(response).to have_http_status(:ok)
    expect(response.body).to include('turbo-frame id="lesson_details"')
    expect(response.body).to include(I18n.t('app.lessons.no_materials'))
    expect(response.body).to include(I18n.t('app.lessons.payment'))
    expect(response.body).to include(I18n.t('app.lessons.admin_only'))
    expect(response.body).to include(I18n.t('app.lessons.activity'))
    expect(response.body).to include(I18n.t('app.lessons.no_notes'))
    expect(response.body).to include(I18n.t('app.lessons.materials'))
    expect(response.body).to include(I18n.t('app.lessons.duplicate_lesson_action'))
    expect(response.body).not_to include(I18n.t('app.lessons.confirm_lesson_outcome'))
  end

  it 'opens the homework form from lesson details without leaving the page' do
    workspace, teacher, subject_record, lesson_type, student = graph
    lesson = create(
      :lesson,
      teacher:,
      subject: subject_record,
      lesson_type:,
      students: [student],
      with_student: false
    )
    sign_in workspace.owner

    get lesson_path(id: lesson.id), headers: { 'Turbo-Frame' => 'lesson_details' }

    expect(response).to have_http_status(:ok)
    expect(response.body).to include(I18n.t('app.lessons.create_homework'))
    expect(response.body).to include('data-action="lesson-drawer#createHomework"')
    expect(response.body).not_to include(%(href="#{homework_path}"))
  end

  it 'shows confirm outcome after the lesson end time in the teacher timezone' do
    workspace, teacher, subject_record, lesson_type, student = graph
    lesson = create(
      :lesson,
      teacher:,
      subject: subject_record,
      lesson_type:,
      students: [student],
      with_student: false,
      starts_at: 2.hours.ago,
      ends_at: 1.hour.ago
    )
    sign_in workspace.owner

    get lesson_path(id: lesson.id), headers: { 'Turbo-Frame' => 'lesson_details' }

    expect(response).to have_http_status(:ok)
    expect(response.body).to include(I18n.t('app.lessons.confirm_lesson_outcome'))
  end

  it 'opens the complete dialog through a turbo frame' do
    workspace, teacher, subject_record, lesson_type, student = graph
    lesson = create(
      :lesson,
      teacher:,
      subject: subject_record,
      lesson_type:,
      students: [student],
      with_student: false,
      starts_at: 2.hours.ago,
      ends_at: 1.hour.ago
    )
    sign_in workspace.owner

    get complete_dialog_lesson_path(id: lesson.id), headers: { 'Turbo-Frame' => 'lesson_dialog' }

    expect(response).to have_http_status(:ok)
    expect(response.body).to include('turbo-frame id="lesson_dialog"')
    expect(response.body).to include(I18n.t('app.lessons.complete_text'))
    expect(response.body).to include(I18n.t('app.lessons.attendance_attended'))
    expect(response.body).to include(I18n.t('app.lessons.attendance_excused'))
    expect(response.body).to include(I18n.t('app.lessons.homework_for_lesson'))
    expect(response.body).to include(I18n.t('app.lessons.create_homework'))
    expect(response.body).to include(I18n.t('app.lessons.skip_homework'))
  end

  it 'opens the cancel dialog through a turbo frame' do
    workspace, teacher, subject_record, lesson_type, student = graph
    lesson = create(
      :lesson,
      teacher:,
      subject: subject_record,
      lesson_type:,
      students: [student],
      with_student: false
    )
    sign_in workspace.owner

    get cancel_dialog_lesson_path(id: lesson.id, reason: 'student_no_show'),
        headers: { 'Turbo-Frame' => 'lesson_dialog' }

    expect(response).to have_http_status(:ok)
    expect(response.body).to include(I18n.t('app.lessons.missed_title'))
    expect(response.body).to include(I18n.t('app.lessons.cancel_without_charge'))
    expect(response.body).to include('value="student_no_show"')
    expect(response.body).to include('data-lesson-outcome-charge-value="charge"')
  end

  it 'opens the delete dialog through a turbo frame' do
    workspace, teacher, subject_record, lesson_type, student = graph
    lesson = create(
      :lesson,
      teacher:,
      subject: subject_record,
      lesson_type:,
      students: [student],
      with_student: false
    )
    sign_in workspace.owner

    get delete_dialog_lesson_path(id: lesson.id), headers: { 'Turbo-Frame' => 'lesson_dialog' }

    expect(response).to have_http_status(:ok)
    expect(response.body).to include(I18n.t('app.lessons.delete_title'))
    expect(response.body).to include(I18n.t('app.lessons.delete_lesson'))
  end

  it 'opens the outcome chooser through a turbo frame' do
    workspace, teacher, subject_record, lesson_type, student = graph
    lesson = create(
      :lesson,
      teacher:,
      subject: subject_record,
      lesson_type:,
      students: [student],
      with_student: false,
      starts_at: 2.hours.ago,
      ends_at: 1.hour.ago
    )
    sign_in workspace.owner

    get outcome_dialog_lesson_path(id: lesson.id), headers: { 'Turbo-Frame' => 'lesson_dialog' }

    expect(response).to have_http_status(:ok)
    expect(response.body).to include(I18n.t('app.lessons.confirm_lesson_outcome'))
    expect(response.body).to include(I18n.t('app.lessons.outcome_completed'))
    expect(response.body).to include(I18n.t('app.lessons.outcome_missed'))
  end

  it 'shows homework status on a completed lesson with assigned homework' do
    workspace, teacher, subject_record, lesson_type, student = graph
    lesson = create(
      :lesson,
      teacher:,
      subject: subject_record,
      lesson_type:,
      students: [student],
      with_student: false,
      status: :completed,
      starts_at: 3.hours.ago,
      ends_at: 2.hours.ago
    )
    create(:homework, workspace:, teacher:, lesson:, students: [student])
    sign_in workspace.owner

    get lessons_path

    expect(response).to have_http_status(:ok)
    expect(response.body).to include(I18n.t('app.homework.statuses.assigned'))
    expect(response.body).to include(I18n.t('app.lessons.view_homework'))
  end

  it 'shows reviewed homework status on the lessons outcome cell' do
    workspace, teacher, subject_record, lesson_type, student = graph
    lesson = create(
      :lesson,
      teacher:,
      subject: subject_record,
      lesson_type:,
      students: [student],
      with_student: false,
      status: :completed,
      starts_at: 3.hours.ago,
      ends_at: 2.hours.ago
    )
    homework = create(:homework, workspace:, teacher:, lesson:, students: [student])
    homework.homework_responses.first.update!(
      status: :reviewed,
      submitted_at: Time.current,
      reviewed_at: Time.current,
      written_response: 'Done'
    )
    sign_in workspace.owner

    get lessons_path

    expect(response).to have_http_status(:ok)
    expect(response.body).to include(%(data-homework-badge=""&gt;#{I18n.t('app.homework.statuses.reviewed')}))
      .or include(%(data-homework-badge="">#{I18n.t('app.homework.statuses.reviewed')}))
  end

  it 'renders the materials library page' do
    workspace, = graph
    sign_in workspace.owner

    get materials_path

    expect(response).to have_http_status(:ok)
    expect(response.body).to include(I18n.t('app.pages.materials.title'))
    expect(response.body).to include(I18n.t('app.materials.library_title'))
  end
end
