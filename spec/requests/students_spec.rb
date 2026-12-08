# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'Student profile' do
  it 'lists timeline notes on the profile notes tab' do
    student = create(:student_profile)
    create(:student_note, student_profile: student, content: 'Parent prefers evening slots.')
    sign_in student.workspace.owner

    get student_path(id: student.id, tab: 'notes')

    expect(response).to have_http_status(:ok)
    expect(response.body).to include('Parent prefers evening slots.')
  end

  it 'creates a timeline note from the profile' do
    student = create(:student_profile)
    sign_in student.workspace.owner

    expect do
      post student_notes_path(student_id: student.id), params: { content: 'Bring the coursebook next time.' }
    end.to change(StudentNote, :count).by(1)

    expect(response).to redirect_to(student_path(student, tab: 'notes'))
    expect(StudentNote.last.content).to eq('Bring the coursebook next time.')
  end

  it 'lists homework from the database on the profile homework tab' do
    student = create(:student_profile)
    teacher = create(:teacher_profile, workspace: student.workspace, first_name: 'Anna')
    student.update!(teacher_profile: teacher)
    open_lesson = create(:lesson, teacher:, status: :completed).tap do |l|
      l.students = [student]
      l.save!
    end
    late_lesson = create(:lesson, teacher:, status: :completed).tap do |l|
      l.students = [student]
      l.save!
    end
    create(:homework, workspace: student.workspace, teacher:, lesson: open_lesson, students: [student],
                      title: 'Profile HW', due_at: 2.days.from_now)
    create(:homework, workspace: student.workspace, teacher:, lesson: late_lesson, students: [student],
                      title: 'Late HW', due_at: 2.days.ago)
    sign_in student.workspace.owner

    get student_path(id: student.id, tab: 'homework')

    expect(response).to have_http_status(:ok)
    expect(response.body).to include('Profile HW')
    expect(response.body).to include(I18n.t('app.homework.statuses.assigned'))
    expect(response.body).to include(I18n.t('app.homework.statuses.overdue'))
    expect(response.body).not_to include(I18n.t('app.student_portal.homework.statuses.in_progress'))
  end

  it 'renders an editable status select next to the edit action' do
    create(:student_profile, status: :trial)
    student = create(:student_profile, status: :trial)
    sign_in student.workspace.owner

    get student_path(id: student.id)

    expect(response).to have_http_status(:ok)
    expect(response.body).to include('name="status"')
    expect(response.body).to include('name="status_only"')
    expect(response.body).to include(I18n.t('app.students.edit_student'))
    expect(response.body).to include(I18n.t('app.statuses.trial'))
  end

  it 'updates only the status from the profile page' do
    student = create(:student_profile, first_name: 'Emma', status: :active)
    sign_in student.workspace.owner

    patch student_path(id: student.id), params: { status_only: '1', status: 'paused' }

    expect(response).to redirect_to(student_path(id: student.id))
    student.reload
    expect(student).to be_paused
    expect(student.first_name).to eq('Emma')
  end

  it 'renders the bulk status dialog for selected students' do
    workspace = create(:workspace)
    first = create(:student_profile, workspace:, status: :active)
    second = create(:student_profile, workspace:, status: :active)
    sign_in workspace.owner

    get status_dialog_students_path, params: { student_ids: [first.id, second.id] },
                                     headers: { 'Turbo-Frame' => 'status_dialog' }

    expect(response).to have_http_status(:ok)
    expect(response.body).to include(I18n.t('app.students.status_dialog_title'))
    expect(response.body).to include(I18n.t('app.students.change_status'))
  end

  it 'updates status for selected students from the index' do
    workspace = create(:workspace)
    first = create(:student_profile, workspace:, first_name: 'Emma', status: :active)
    second = create(:student_profile, workspace:, first_name: 'Noah', status: :trial)
    sign_in workspace.owner

    patch bulk_status_students_path, params: { student_ids: [first.id, second.id], status: 'paused' }

    expect(response).to redirect_to(students_path)
    expect(first.reload).to be_paused
    expect(second.reload).to be_paused
    expect(first.first_name).to eq('Emma')
  end

  it 'shows the pause cancel reason on the student lessons tab' do
    workspace = create(:workspace)
    teacher = create(:teacher_profile, workspace:)
    student = create(:student_profile, workspace:, status: :paused)
    reason = I18n.t('app.lessons.cancelled_student_paused')
    create(
      :lesson,
      teacher:,
      students: [student],
      with_student: false,
      status: :cancelled,
      notes: reason
    )
    sign_in workspace.owner

    get student_path(id: student.id)

    expect(response).to have_http_status(:ok)
    expect(response.body).to include("data-cancel-reason=\"#{reason}\"")
    expect(response.body).to include(reason)
  end
end
