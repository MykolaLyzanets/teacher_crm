# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'Individual user student bulk and learner type (feature)', :individual_feature, type: :feature, js: true do
  let!(:owner) do
    register_individual_via_ui!(email: "bulk-#{SecureRandom.hex(3)}@example.com", full_name: 'Bulk Owner')
  end

  it 'hides bulk selection checkboxes for solo teacher' do
    email = "solo-#{SecureRandom.hex(2)}@example.com"
    create_student_via_ui!(
      first_name: 'Solo',
      last_name: 'Kid',
      email:
    )

    visit students_path
    expect(page).to have_content(email, wait: 10)
    expect(page).not_to have_css('[data-students-target="checkbox"]')
    expect(page).not_to have_css('[data-students-target="selectAll"]')
    expect(page).not_to have_css('[data-students-target="bulk"]')
    expect(page).not_to have_button(I18n.t('app.students.assign_teacher'))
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
