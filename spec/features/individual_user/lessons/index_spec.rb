# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'Individual user lessons index (feature)', :individual_feature, type: :feature, js: true do
  let!(:owner) do
    register_individual_via_ui!(email: "lesidx-#{SecureRandom.hex(3)}@example.com", full_name: 'Lessons Index')
  end
  let!(:subject_record) { setup_math_catalog_via_ui! }
  let!(:student) do
    create_student_via_ui!(
      first_name: 'Lex',
      last_name: 'Kid',
      email: "lex-#{SecureRandom.hex(2)}@example.com",
      price_uah: 500
    )
  end
  let!(:lesson) do
    create_lesson_via_calendar_ui!(student:, date: 5.days.from_now.to_date.iso8601)
  end

  it 'filters by tab and search and hides teacher filter for solo' do
    visit lessons_path
    expect(page).not_to have_css('[data-lessons-target="teacher"]')
    expect(page).to have_content('Lex', wait: 10)

    find('[data-lessons-target="tab"][data-tab="upcoming"]').click
    expect(page).to have_content('Lex', wait: 5)

    find('[data-lessons-target="search"]').set('Lex')
    expect(page).to have_content('Lex', wait: 5)

    find('[data-lessons-target="tab"][data-tab="cancelled"]').click
    expect(page).to have_css('[data-lessons-target="filterEmpty"], .lessons-page__empty', wait: 5)
      .or have_no_content('Lex')
  end
end
