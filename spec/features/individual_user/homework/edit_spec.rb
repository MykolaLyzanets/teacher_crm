# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'Individual user homework edit (feature)', :individual_feature, type: :feature, js: true do
  let!(:owner) do
    register_individual_via_ui!(email: "hwed-#{SecureRandom.hex(3)}@example.com", full_name: 'HW Edit')
  end
  let!(:subject_record) { setup_math_catalog_via_ui! }
  let!(:student) do
    create_student_via_ui!(
      first_name: 'HwEd',
      last_name: 'Kid',
      email: "hwed-#{SecureRandom.hex(2)}@example.com",
      price_uah: 500
    )
  end
  let!(:homework) do
    ensure_uah_currency!
    top_up_student_via_ui!(student, amount_uah: 2000)
    lesson = create_lesson_via_calendar_ui!(student:, date: 2.days.ago.to_date.iso8601)
    complete_lesson_via_ui!(lesson)
    assign_homework_via_ui!(title: 'Edit me', instructions: 'Do work')
  end

  it 'updates homework title through the edit form' do
    visit homework_path
    expect(page).to have_content('Edit me', wait: 10)

    find('button[data-action="homework#openEdit"]', match: :first).click
    expect(page).to have_css('[data-homework-target="formModal"]:not([hidden])', wait: 10)
    find('[data-homework-target="formName"]').set('Edited title')
    find('[data-homework-target="formSubmit"]').click

    expect(page).to have_content('Edited title', wait: 10)
    expect(homework.reload.title).to eq('Edited title')
  end

  it 'shows homework index stats after assignment' do
    visit homework_path
    expect(page).to have_content('Edit me', wait: 10)
    expect(page).to have_css('.homework-page__stat, [data-homework-target]', wait: 5)
  end
end
