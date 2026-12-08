# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'Individual user calendar navigation (feature)', :individual_feature, type: :feature, js: true do
  let!(:owner) do
    register_individual_via_ui!(email: "calnav-#{SecureRandom.hex(3)}@example.com", full_name: 'Cal Nav')
  end

  it 'navigates previous, today, and next periods' do
    visit calendar_path
    expect(page).to have_css('[data-calendar-target="title"]', wait: 10)
    find('button[data-action="calendar#next"]').click
    find('button[data-action="calendar#today"]').click
    find('button[data-action="calendar#previous"]').click
    expect(page).to have_css('[data-calendar-target="title"]', wait: 5)
  end

  it 'switches calendar views and toggles filters panel' do
    visit calendar_path
    find('button[data-view="week"]').click
    expect(page).to have_css('button[data-view="week"][aria-selected="true"]', wait: 5)

    find('button[data-view="day"]').click
    expect(page).to have_css('button[data-view="day"][aria-selected="true"]', wait: 5)

    find('button[data-view="agenda"]').click
    expect(page).to have_css('button[data-view="agenda"][aria-selected="true"]', wait: 5)

    find('[data-calendar-target="filtersToggle"]').click
    expect(page).to have_css('#calendar-filters:not(.calendar-page__filters--hidden)', wait: 5)
      .or have_css('[data-calendar-target="filters"]:not(.calendar-page__filters--hidden)', wait: 5)
    expect(page).not_to have_css('[data-calendar-target="filterTeacher"]')
  end

  it 'filters calendar events by student' do
    setup_math_catalog_via_ui!
    student = create_student_via_ui!(
      first_name: 'Filter',
      last_name: 'Stu',
      email: "calfilt-#{SecureRandom.hex(2)}@example.com",
      price_uah: 500
    )
    create_lesson_via_calendar_ui!(student:, date: Date.current.iso8601)

    visit calendar_path
    find('[data-calendar-target="filtersToggle"]').click
    student_filter = first('[data-calendar-target="filterStudent"], select[data-calendar-target="studentFilter"], select[name="student_id"]', wait: 5)
    option = student_filter.all('option').find { |node| node.text.include?('Filter') }
    student_filter.select(option.text)
    expect(page).to have_css('[data-calendar-target="title"]', wait: 5)
  end
end

