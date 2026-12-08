# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'Individual user students filters (feature)', :individual_feature, type: :feature, js: true do
  let!(:owner) do
    register_individual_via_ui!(email: "filt-#{SecureRandom.hex(3)}@example.com", full_name: 'Filter Owner')
  end

  before do
    create_student_via_ui!(first_name: 'Alpha', last_name: 'One', email: "alpha-#{SecureRandom.hex(2)}@example.com")
    create_student_via_ui!(first_name: 'Beta', last_name: 'Two', email: "beta-#{SecureRandom.hex(2)}@example.com")
  end

  it 'filters students by search text' do
    visit students_path
    find('[data-students-target="search"]').set('Alpha')
    expect(page).to have_content('Alpha', wait: 5)
    expect(page).not_to have_css('.students-page__list', text: 'Beta')
  end

  it 'filters by archived status after archiving one student' do
    student = StudentProfile.find_by!(first_name: 'Beta')
    visit students_path
    visit delete_dialog_students_path(student_id: student.id)
    expect(page).to have_button(I18n.t('app.students.delete_confirm'), wait: 10)
    click_button I18n.t('app.students.delete_confirm')
    expect(page).to have_current_path(students_path, wait: 15)
    expect(student.reload).to be_archived

    find('[data-students-target="status"]').select(I18n.t('app.statuses.archived'))
    expect(page).to have_content('Beta', wait: 5)
  end


  it 'does not show teacher filter for individual workspace' do
    visit students_path
    expect(page).not_to have_css('[data-students-target="teacher"]')
  end
end
