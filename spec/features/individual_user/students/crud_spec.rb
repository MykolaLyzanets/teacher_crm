# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'Individual user students (feature)', :individual_feature, type: :feature, js: true do
  let!(:owner) do
    register_individual_via_ui!(email: "stu-owner-#{SecureRandom.hex(3)}@example.com", full_name: 'Student Owner')
  end

  it 'creates a student via the form and auto-assigns the sole teacher' do
    student = create_student_via_ui!(
      first_name: 'Anna',
      last_name: 'Solo',
      email: "anna-#{SecureRandom.hex(3)}@example.com",
      phone: '+380671112233'
    )

    expect(student.workspace).to eq(owner.workspace)
    expect(student.teacher_profile).to eq(owner.teacher_profile)
    expect(student.first_name).to eq('Anna')
    expect(page).to have_content('Anna')
  end

  it 'shows validation errors when required fields are blank' do
    visit new_student_path
    fill_in 'first_name', with: ''
    fill_in 'last_name', with: ''
    fill_in 'email', with: ''
    first('button[type="submit"][form="student-form"], button[data-students-target="submitBtn"]').click

    expect(StudentProfile.count).to eq(0)
    expect(page).to have_current_path(students_path).or have_css('.students-page__field-error, .students-page__form')
  end

  it 'lists own students, opens profiles, edits and archives one' do
    first = create_student_via_ui!(
      first_name: 'EditMe',
      last_name: 'One',
      email: "edit-#{SecureRandom.hex(3)}@example.com"
    )
    create_student_via_ui!(
      first_name: 'KeepMe',
      last_name: 'Two',
      email: "keep-#{SecureRandom.hex(3)}@example.com"
    )

    visit students_path
    expect(page).to have_content('EditMe')
    expect(page).to have_content('KeepMe')

    click_link 'EditMe', match: :first
    expect(page).to have_content('EditMe')

    visit edit_student_path(id: first.id)
    find('input[name="first_name"]').set('Edited')
    find('input[name="phone"]').set('+380679998877')
    first('button[type="submit"][form="student-form"], button[data-students-target="submitBtn"]').click
    expect(page).to have_content('Edited', wait: 10)
    expect(first.reload.first_name).to eq('Edited')
    expect(first.phone).to eq('+380679998877')

    visit delete_dialog_students_path(student_id: first.id)
    expect(page).to have_button(I18n.t('app.students.delete_confirm'), wait: 10)
    click_button I18n.t('app.students.delete_confirm')
    expect(page).to have_current_path(students_path, wait: 10)
    expect(first.reload).to be_archived
  end

  it 'adds 10 different students through the UI' do
    students = 10.times.map do |i|
      create_student_via_ui!(
        first_name: "Kid#{i + 1}",
        last_name: 'Batch',
        email: "kid-batch-#{i + 1}-#{SecureRandom.hex(2)}@example.com"
      )
    end

    expect(students.size).to eq(10)
    expect(owner.workspace.student_profiles.kept.count).to eq(10)
    expect(students.map(&:teacher_id).uniq).to eq([owner.teacher_profile.id])

    visit students_path
    expect(page).to have_content('Kid1')
    expect(page).to have_content('Kid10')
  end

  it 'does not show another workspace student in the list' do
    create_student_via_ui!(
      first_name: 'MineOnly',
      last_name: 'A',
      email: "mine-#{SecureRandom.hex(3)}@example.com"
    )
    foreign = create_individual_workspace!(full_name: 'Other Feature')
    create_individual_student!(
      workspace: foreign,
      teacher: foreign.owner.teacher_profile,
      index: 99,
      first_name: 'HiddenForeign'
    )

    visit students_path
    expect(page).to have_content('MineOnly')
    expect(page).not_to have_content('HiddenForeign')
  end
end
