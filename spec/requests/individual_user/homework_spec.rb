# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'Individual user homework', :individual_user, type: :request do
  let!(:workspace) { create_individual_workspace!(full_name: 'Homework Owner') }
  let(:owner) { workspace.owner }
  let(:teacher) { owner.teacher_profile }
  let!(:subject_record) { create(:subject, workspace:, teacher_profile: teacher, name: 'English') }
  let!(:lesson_type) { create(:lesson_type, subject: subject_record, name: 'Individual', mode: :individual) }
  let!(:student) { create_individual_student!(workspace:, teacher:, index: 1) }
  let!(:lesson) do
    create_individual_lesson!(
      teacher:,
      subject_record:,
      lesson_type:,
      student:,
      starts_at: 2.days.from_now.change(hour: 10, min: 0, sec: 0),
      status: :completed
    ).tap do |record|
      record.update!(status: :completed, attendance: :present, actual_duration_minutes: 60)
    end
  end

  before { sign_in owner }

  it 'creates homework for a lesson and student' do
    due_date = 1.week.from_now.to_date.iso8601

    expect do
      post homeworks_path, params: {
        lessonId: lesson.id,
        studentIds: [student.id],
        title: 'Practice verbs',
        instructions: 'Write 10 sentences.',
        dueDate: due_date,
        dueTime: '18:00'
      }, as: :json
    end.to change(Homework, :count).by(1)

    expect(response).to have_http_status(:created)
    homework = Homework.order(:id).last
    expect(homework.title).to eq('Practice verbs')
    expect(homework.teacher).to eq(teacher)
    expect(homework.students).to contain_exactly(student)
    expect(homework.lesson).to eq(lesson)
  end

  it 'updates homework fields' do
    homework = create(:homework, workspace:, teacher:, lesson:, students: [student], title: 'Old')
    due_date = 2.weeks.from_now.to_date.iso8601

    patch "/ua/homeworks/#{homework.id}", params: {
      title: 'New title',
      instructions: 'Updated text',
      dueDate: due_date,
      dueTime: '20:00'
    }, as: :json

    expect(response).to have_http_status(:ok)
    expect(homework.reload.title).to eq('New title')
    expect(homework.instructions).to eq('Updated text')
  end

  it 'rejects invalid due date on create' do
    expect do
      post homeworks_path, params: {
        lessonId: lesson.id,
        studentIds: [student.id],
        instructions: 'Bad due',
        dueDate: 'not-a-date'
      }, as: :json
    end.not_to change(Homework, :count)

    expect(response).to have_http_status(:unprocessable_entity)
  end

  it 'reviews a submitted homework' do
    homework = create(:homework, workspace:, teacher:, lesson:, students: [student], title: 'Review me')
    response_record = homework.homework_students.first.ensure_response!
    response_record.update!(
      status: :submitted,
      submitted_at: Time.current,
      written_response: 'Done'
    )

    post review_homework_path(id: homework.id), params: {
      decision: 'reviewed',
      feedback: 'Great work',
      score: 10
    }, as: :json

    expect(response).to have_http_status(:ok)
    expect(response_record.reload).to be_reviewed
    expect(homework.reload.computed_status).to eq('reviewed')
  end

  it 'shows homework on student profile tab' do
    create(:homework, workspace:, teacher:, lesson:, students: [student], title: 'Profile HW', due_at: 3.days.from_now)

    get student_path(id: student.id, tab: 'homework')
    expect(response).to have_http_status(:ok)
    expect(response.body).to include('Profile HW')
  end

  it 'cannot create homework on another workspace lesson' do
    foreign = create_individual_workspace!(full_name: 'Other HW')
    foreign_teacher = foreign.owner.teacher_profile
    foreign_subject = create(:subject, workspace: foreign, teacher_profile: foreign_teacher)
    foreign_type = create(:lesson_type, subject: foreign_subject)
    foreign_student = create_individual_student!(workspace: foreign, teacher: foreign_teacher, index: 1)
    foreign_lesson = create_individual_lesson!(
      teacher: foreign_teacher,
      subject_record: foreign_subject,
      lesson_type: foreign_type,
      student: foreign_student,
      starts_at: 3.days.from_now.change(hour: 10, min: 0, sec: 0)
    )

    expect do
      post homeworks_path, params: {
        lessonId: foreign_lesson.id,
        studentIds: [foreign_student.id],
        instructions: 'Nope',
        dueDate: 1.week.from_now.to_date.iso8601
      }, as: :json
    end.not_to change(Homework, :count)

    expect(response).to have_http_status(:not_found).or have_http_status(:forbidden).or have_http_status(:unprocessable_entity)
  end
end
