# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'Individual user student bulk and learner type (feature)', :individual_feature, type: :feature, js: true do
  let!(:owner) do
    register_individual_via_ui!(email: "bulk-#{SecureRandom.hex(3)}@example.com", full_name: 'Bulk Owner')
  end

  it 'changes status via bulk status dialog' do
    student = create_student_via_ui!(
      first_name: 'Bulk',
      last_name: 'One',
      email: "bulk1-#{SecureRandom.hex(2)}@example.com"
    )

    visit students_path
    find("input[type='checkbox'][value='#{student.id}']", visible: :all).set(true)
    expect(page).to have_css('[data-students-target="bulk"]:not(.students-page__bulk--hidden)', wait: 5)
    click_button I18n.t('app.students.change_status')
    expect(page).to have_css('turbo-frame#status_dialog .danlio-modal', wait: 10)

    within('turbo-frame#status_dialog form') do
      page.execute_script(<<~JS)
        document.querySelectorAll('#status_dialog input[name="status"]').forEach((input) => {
          input.checked = input.value === 'paused';
        });
      JS
      find('input[name="status"][value="paused"]', visible: :all)
      click_button I18n.t('app.students.change_status')
    end

    expect(page).to have_current_path(students_path, wait: 15)
    expect(student.reload.status).to eq('paused')
  end

  it 'opens assign-teacher dialog for selected students' do
    student = create_student_via_ui!(
      first_name: 'Assign',
      last_name: 'One',
      email: "asgn-#{SecureRandom.hex(2)}@example.com"
    )

    visit students_path
    find("input[type='checkbox'][value='#{student.id}']", visible: :all).set(true)
    click_button I18n.t('app.students.assign_teacher')
    expect(page).to have_css('turbo-frame#assign_dialog .danlio-modal', wait: 10)
  end

  it 'shows parent fields when child learner type is selected' do
    visit new_student_path
    find('input[name="learner_type"][value="child"]', visible: :all).find(:xpath, './ancestor::label[1]').click
    expect(page).to have_css('[data-students-target="parentGuardianBlock"]:not([hidden])', wait: 5)
    expect(page).to have_field('parent_name')
  end

  it 'keeps invite checkbox available on create form' do
    visit new_student_path
    checkbox = find('[data-students-target="inviteCheckbox"]', visible: :all)
    expect(checkbox).to be_checked
    page.execute_script('arguments[0].click()', checkbox.native)
    expect(checkbox.reload).not_to be_checked
    page.execute_script('arguments[0].click()', checkbox.native)
    expect(checkbox.reload).to be_checked
  end
end
