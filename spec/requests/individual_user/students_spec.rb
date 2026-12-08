# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'Individual user students', :individual_user, type: :request do
  let!(:workspace) { create_individual_workspace!(full_name: 'Student Owner') }
  let(:owner) { workspace.owner }
  let(:teacher) { owner.teacher_profile }

  before { sign_in owner }

  def create_via_http!(index:, **extra)
    post students_path, params: student_create_params(
      first_name: "Kid#{index}",
      last_name: 'Solo',
      email: "kid#{index}-#{SecureRandom.hex(4)}@example.com",
      **extra
    )
  end

  it 'creates a student and auto-assigns the sole teacher' do
    expect do
      create_via_http!(index: 1)
    end.to change(StudentProfile, :count).by(1)
       .and change(User.where(role: :student), :count).by(1)

    student = StudentProfile.order(:id).last
    expect(response).to redirect_to(student_path(student))
    expect(student.workspace).to eq(workspace)
    expect(student.teacher_profile).to eq(teacher)
    expect(student.first_name).to eq('Kid1')
  end

  it 'rejects student without required name fields' do
    expect do
      post students_path, params: student_create_params(
        first_name: '',
        last_name: '',
        email: 'blank-name@example.com'
      )
    end.not_to change(StudentProfile, :count)

    expect(response).to have_http_status(:unprocessable_entity)
  end

  it 'rejects student without email' do
    expect do
      post students_path, params: student_create_params(
        first_name: 'No',
        last_name: 'Email',
        email: ''
      )
    end.not_to change(StudentProfile, :count)

    expect(response).to have_http_status(:unprocessable_entity)
  end

  it 'updates student details and status' do
    student = create_individual_student!(workspace:, teacher:, index: 1)

    patch student_path(id: student.id), params: {
      first_name: 'Renamed',
      last_name: student.last_name,
      email: student.user.email,
      status: 'active',
      phone: '+380671112233'
    }
    expect(response).to redirect_to(student_path(student))
    expect(student.reload.first_name).to eq('Renamed')
    expect(student.phone).to eq('+380671112233')

    patch student_path(id: student.id), params: { status_only: '1', status: 'paused' }
    expect(student.reload).to be_paused
  end

  it 'archives a student on destroy' do
    student = create_individual_student!(workspace:, teacher:, index: 2)

    delete student_path(id: student.id)

    expect(response).to redirect_to(students_path)
    expect(student.reload).to be_archived
  end

  it 'adds 10 students for one individual owner' do
    expect do
      10.times { |i| create_via_http!(index: i + 1) }
    end.to change(StudentProfile, :count).by(10)

    expect(workspace.student_profiles.kept.count).to eq(10)
    expect(workspace.student_profiles.kept.pluck(:teacher_id).uniq).to eq([teacher.id])
  end

  it 'lists only own students on index' do
    own = create_individual_student!(workspace:, teacher:, index: 1, first_name: 'Mine')
    foreign_ws = create_individual_workspace!(full_name: 'Other Owner')
    create_individual_student!(
      workspace: foreign_ws,
      teacher: foreign_ws.owner.teacher_profile,
      index: 99,
      first_name: 'Foreign'
    )

    get students_path
    expect(response).to have_http_status(:ok)
    expect(response.body).to include(own.first_name)
    expect(response.body).not_to include('Foreign')
  end

  it 'cannot destroy another workspace student' do
    foreign_ws = create_individual_workspace!(full_name: 'Other Owner')
    foreign = create_individual_student!(
      workspace: foreign_ws,
      teacher: foreign_ws.owner.teacher_profile,
      index: 5
    )

    delete student_path(id: foreign.id)

    expect(foreign.reload).not_to be_archived
    expect(foreign).to be_active
  end
end
