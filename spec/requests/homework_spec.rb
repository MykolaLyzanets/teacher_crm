# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'Homework page' do
  it 'renders the teacher homework workspace with assignments from the database' do
    workspace = create(:workspace)
    teacher = create(:teacher_profile, workspace:, first_name: 'Ava', last_name: 'Thompson')
    student = create(:student_profile, workspace:, teacher_profile: teacher, first_name: 'Emma')
    homework = create(
      :homework,
      workspace:,
      teacher:,
      students: [student],
      title: 'Past Simple Practice',
      instructions: 'Write five sentences.'
    )
    row = homework.homework_students.first
    row.homework_response.update!(status: :submitted, submitted_at: Time.current, written_response: 'I went home.')

    sign_in workspace.owner

    get homework_path

    expect(response).to have_http_status(:ok)
    expect(response.body).to include(I18n.t('app.homework.title'))
    expect(response.body).to include('Past Simple Practice')
    expect(response.body).to include(I18n.t('app.homework.tab_to_review'))
    expect(response.body).to include(I18n.t('app.homework.student_submission'))
  end

  it 'shows lesson time and excused attendance in the select-lesson modal' do
    workspace = create(:workspace)
    teacher = create(:teacher_profile, workspace:)
    student = create(:student_profile, workspace:, teacher_profile: teacher, first_name: 'Тест', last_name: 'E2E')
    zone = ActiveSupport::TimeZone[teacher.time_zone]
    build(
      :lesson,
      teacher:,
      with_student: false,
      status: :completed,
      attendance: :excused,
      starts_at: zone.local(2026, 12, 4, 9, 0, 0),
      ends_at: zone.local(2026, 12, 4, 10, 0, 0)
    ).tap do |record|
      record.students = [student]
      record.save!
    end
    build(
      :lesson,
      teacher:,
      with_student: false,
      status: :completed,
      attendance: :present,
      starts_at: zone.local(2026, 12, 4, 14, 0, 0),
      ends_at: zone.local(2026, 12, 4, 15, 0, 0)
    ).tap do |record|
      record.students = [student]
      record.save!
    end

    sign_in workspace.owner

    get homework_modals_path, headers: { 'Turbo-Frame' => 'homework_modals' }

    expect(response).to have_http_status(:ok)
    expect(response.body).to include('09:00–10:00')
    expect(response.body).to include('14:00–15:00')
    expect(response.body).to include(I18n.t('app.lessons.attendance_excused'))
    expect(response.body).to include(I18n.t('app.lessons.attendance_attended'))
  end

  it 'redirects students to the student portal' do
    user = create(:user, :student)
    sign_in user

    get homework_path

    expect(response).to redirect_to(student_root_path)
  end
end
