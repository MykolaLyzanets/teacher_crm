# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'Individual user lessons filters and outcome menu (feature)', :individual_feature, type: :feature, js: true do
  let!(:owner) do
    register_individual_via_ui!(email: "lesf-#{SecureRandom.hex(3)}@example.com", full_name: 'Lessons Filters')
  end
  let!(:subject_record) { setup_math_catalog_via_ui! }
  let!(:student) do
    create_student_via_ui!(
      first_name: 'Filt',
      last_name: 'Kid',
      email: "lesf-#{SecureRandom.hex(2)}@example.com",
      price_uah: 500
    )
  end
  let!(:lesson) do
    create_lesson_via_calendar_ui!(student:, date: 2.days.ago.to_date.iso8601)
  end

  it 'clears filters after an empty search' do
    visit lessons_path
    find('[data-lessons-target="search"]').set('ZZZ-no-match')
    expect(page).to have_css('[data-lessons-target="filterEmpty"], .lessons-page__empty', wait: 5)
      .or have_no_content('Filt')

    find('button[data-action="lessons#clearFilters"]').click
    expect(page).to have_content('Filt', wait: 10)
  end

  it 'opens outcome choices for a past scheduled lesson' do
    visit lessons_path
    visit outcome_dialog_lesson_path(id: lesson.id)
    expect(page).to have_css('.lessons-page__outcome-choices, .danlio-modal', wait: 10)
    expect(page).to have_content(I18n.t('app.lessons.outcome_completed'), wait: 5)
    expect(page).to have_content(I18n.t('app.lessons.outcome_missed'), wait: 5)
  end
end
