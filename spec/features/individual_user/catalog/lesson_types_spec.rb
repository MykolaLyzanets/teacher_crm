# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'Individual user lesson catalog validations (feature)', :individual_feature, type: :feature, js: true do
  before do
    register_individual_via_ui!(email: "cat-#{SecureRandom.hex(3)}@example.com", full_name: 'Catalog Owner')
    visit settings_lesson_types_path
  end

  it 'shows an error when adding a blank subject name' do
    find('[data-lesson-types-target="newSubject"]').set('')
    click_button I18n.t('app.lesson_types.add_lesson')
    expect(page).to have_css('[data-lesson-types-target="addError"]', wait: 5)
    expect(Subject.count).to eq(0)
  end

  it 'rejects a duplicate subject name' do
    find('[data-lesson-types-target="newSubject"]').set('Math')
    click_button I18n.t('app.lesson_types.add_lesson')
    expect(page).to have_css('.lt-subject__name', text: 'Math', wait: 10)

    find('[data-lesson-types-target="newSubject"]').set('Math')
    click_button I18n.t('app.lesson_types.add_lesson')
    expect(page).to have_css('[data-lesson-types-target="addError"]', wait: 5)
    expect(Subject.where(name: 'Math').count).to eq(1)
  end
end
