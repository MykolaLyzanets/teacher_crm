# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'Individual student portal invite flow (feature)', :individual_feature, type: :feature, js: true do
  let(:owner_password) { IndividualFeatureHelpers::PASSWORD }
  let!(:owner) do
    register_individual_via_ui!(
      email: "portal-owner-#{SecureRandom.hex(3)}@example.com",
      full_name: 'Portal Owner',
      password: owner_password
    )
  end
  let!(:subject_record) { setup_math_catalog_via_ui! }
  let(:student_email) { "portal-kid-#{SecureRandom.hex(3)}@example.com" }

  def sign_out_via_ui!
    visit dashboard_path
    find('[data-profile-menu-target="button"]').click
    find('button.app-header__logout, .app-header__logout').click
    expect(page).to have_css('body', wait: 10)
  end

  def sign_in_as!(email:, password:)
    visit new_user_session_path
    fill_in 'user_email', with: email
    fill_in 'user_password', with: password
    click_button I18n.t('sessions.submit')
  end

  def create_invited_student!
    visit new_student_path
    fill_student_form!(first_name: 'Portal', last_name: 'Kid', email: student_email)
    if page.has_field?('invite_to_workspace', type: 'checkbox', wait: 1)
      check 'invite_to_workspace', allow_label_click: true
    end
    before_ids = StudentProfile.pluck(:id)
    first('button[type="submit"][form="student-form"], button[data-students-target="submitBtn"]').click
    expect(page).to have_current_path(%r{/students/\d+}, wait: 15)
    student = StudentProfile.where.not(id: before_ids).order(:id).last
    expect(student).to be_present
    student
  end

  it 'rejects invalid portal credentials for an invited student' do
    create_invited_student!
    sign_out_via_ui!

    sign_in_as!(email: student_email, password: 'WrongPass1!')
    expect(page).to have_current_path(%r{/users/sign_in}, wait: 10)
  end

  it 'signs the invited student into the portal and submits homework' do
    student = create_invited_student!
    lesson = create_individual_lesson!(
      teacher: owner.teacher_profile,
      subject_record:,
      lesson_type: subject_record.lesson_types.first,
      student:,
      starts_at: 3.days.ago.change(hour: 10),
      status: :completed
    )
    homework = create(
      :homework,
      workspace: owner.workspace,
      teacher: owner.teacher_profile,
      lesson:,
      title: 'Portal Submit HW',
      students: [student]
    )

    sign_out_via_ui!
    sign_in_as!(email: student_email, password: student_email)
    expect(page).to have_current_path(student_calendar_path, wait: 15).or have_current_path(student_root_path, wait: 15)

    visit student_homework_path
    expect(page).to have_content('Portal Submit HW', wait: 10)

    card = find('[data-student-homework-target="card"]', text: 'Portal Submit HW', wait: 10)
    within(card) do
      find('button[data-action="student-homework#openDetails"]', match: :first).click
    end
    expect(page).to have_css('[data-student-homework-target="drawer"]:not(.sp-drawer--hidden)', wait: 10)
    find('[data-student-homework-target="drawerResponse"]').set('Portal answer text')
    find('[data-student-homework-target="drawerSubmit"]').click
    expect(page).to have_css('[data-student-homework-target="drawerFootConfirm"]:not([hidden])', wait: 5)
    find('button[data-action="student-homework#confirmSubmit"]').click

    response = homework.homework_students.first.homework_response.reload
    deadline = Process.clock_gettime(Process::CLOCK_MONOTONIC) + 15
    loop do
      break if response.reload.submitted?
      break if Process.clock_gettime(Process::CLOCK_MONOTONIC) > deadline

      sleep 0.3
    end
    expect(response).to be_submitted
    expect(response.written_response).to include('Portal answer text')
  end
end
