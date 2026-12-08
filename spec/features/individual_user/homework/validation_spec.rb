# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'Individual user homework validations (feature)', :individual_feature, type: :feature, js: true do
  let!(:owner) do
    register_individual_via_ui!(email: "hwval-#{SecureRandom.hex(3)}@example.com", full_name: 'HW Val')
  end

  it 'shows empty lesson selection when no completed lessons exist' do
    visit homework_path
    first('button[data-action="homework#openAdd"]').click
    expect(page).to have_css('[data-homework-target="lessonEmpty"], .homework-page__lesson-empty', wait: 10)
    expect(page).not_to have_css('button.homework-page__lesson-btn')
  end

  it 'requires due date and instructions when assigning' do
    setup_math_catalog_via_ui!
    student = create_student_via_ui!(
      first_name: 'HwVal',
      last_name: 'Kid',
      email: "hwval-#{SecureRandom.hex(2)}@example.com",
      price_uah: 500
    )
    ensure_uah_currency!
    top_up_student_via_ui!(student, amount_uah: 2000)
    lesson = create_lesson_via_calendar_ui!(student:, date: 2.days.ago.to_date.iso8601)
    complete_lesson_via_ui!(lesson)

    visit homework_path
    first('button[data-action="homework#openAdd"]').click
    first('button.homework-page__lesson-btn').click
    expect(page).to have_css('[data-homework-target="formSubmit"]', wait: 10)

    find('[data-homework-target="formName"]').set('Incomplete HW')
    find('[data-homework-target="formInstructions"]').set('')
    before = Homework.count
    find('[data-homework-target="formSubmit"]').click
    expect(Homework.count).to eq(before)
    expect(page).to have_css('[data-homework-target="formError"], [data-homework-target="formDueError"]', wait: 5)
  end
end
