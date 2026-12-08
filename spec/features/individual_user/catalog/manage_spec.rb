# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'Individual user lesson catalog management (feature)', :individual_feature, type: :feature, js: true do
  before do
    register_individual_via_ui!(email: "catm-#{SecureRandom.hex(3)}@example.com", full_name: 'Catalog Manager')
    setup_math_catalog_via_ui!
  end

  it 'renames a subject' do
    visit settings_lesson_types_path
    expect(page).to have_css('.lt-subject__name', text: 'Math', wait: 10)

    find('button[data-action="lesson-types#startRename"]', match: :first).click
    find('[data-role="rename-input"]').set('Algebra')
    find('button[data-action="lesson-types#confirmRename"]').click

    expect(page).to have_css('.lt-subject__name', text: 'Algebra', wait: 10)
    expect(Subject.find_by(name: 'Algebra')).to be_present
  end

  it 'deletes a subject after confirmation' do
    visit settings_lesson_types_path
    find('button[data-action="lesson-types#askDeleteSubject"]', match: :first).click
    expect(page).to have_css('[data-lesson-types-target="deleteDialog"], .danlio-modal', wait: 10)
    find('button[data-action="lesson-types#confirmDeleteSubject"]').click

    expect(page).to have_css('button[data-action="lesson-types#reactivateSubject"]', wait: 10)
      .or have_no_css('.lt-subject__name', text: 'Math', wait: 10)
    expect(Subject.find_by!(name: 'Math').is_active).to be(false)
  end

  it 'edits a lesson type duration' do
    visit settings_lesson_types_path
    find('button[data-action="lesson-types#openEdit"]', match: :first).click
    expect(page).to have_css('[data-lesson-types-target="duration"]', wait: 10)
    find('[data-lesson-types-target="duration"]').set('45')
    find('[data-lesson-types-target="dialogSubmit"]').click

    expect(page).to have_content(/45/, wait: 10)
    expect(LessonType.order(:id).last.default_duration_minutes).to eq(45)
  end

  it 'deletes a lesson type after confirmation' do
    visit settings_lesson_types_path
    type = LessonType.order(:id).last
    find('button[data-action="lesson-types#askDelete"]', match: :first).click
    expect(page).to have_css('button[data-action="lesson-types#confirmDelete"]', wait: 10)
    find('button[data-action="lesson-types#confirmDelete"]').click

    expect(page).to have_css('button[data-action="lesson-types#reactivate"]', wait: 10)
      .or have_css('.lt-row.is-inactive', wait: 10)
    expect(type.reload.is_active).to be(false)
  end
end


