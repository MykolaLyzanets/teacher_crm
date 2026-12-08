# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'Individual user calendar lesson edit/delete (feature)', :individual_feature, type: :feature, js: true do
  let!(:owner) do
    register_individual_via_ui!(email: "caled-#{SecureRandom.hex(3)}@example.com", full_name: 'Cal Edit')
  end
  let!(:subject_record) { setup_math_catalog_via_ui! }
  let!(:student) do
    create_student_via_ui!(
      first_name: 'Cal',
      last_name: 'Edit',
      email: "caled-#{SecureRandom.hex(2)}@example.com",
      price_uah: 500
    )
  end
  let!(:lesson) do
    create_lesson_via_calendar_ui!(student:, date: 3.days.from_now.to_date.iso8601, notes: 'Original note')
  end

  it 'edits lesson notes from the calendar edit drawer' do
    visit lessons_path
    expect(page).to have_content('Cal', wait: 10)
    find("a[href*='lesson_id=#{lesson.id}']", match: :first).click
    expect(page).to have_css('[data-calendar-target="drawerSubmit"]', wait: 15)
    find('[data-calendar-target="draftNotes"]').set('Updated note')
    find('[data-calendar-target="drawerSubmit"]').click
    expect(page).to have_no_css('[data-calendar-target="drawerSubmit"]', wait: 15)
    expect(lesson.reload.notes).to eq('Updated note')
  end

  it 'deletes a scheduled lesson from the delete dialog' do
    visit lessons_path
    expect(page).to have_content('Cal', wait: 10)
    visit delete_dialog_lesson_path(id: lesson.id)
    expect(page).to have_css('form[action*="lessons"]', wait: 10)
    within('form[action*="lessons"]') do
      click_button I18n.t('app.lessons.delete_lesson')
    end

    expect(page).to have_current_path(lessons_path, wait: 15).or have_no_content('Original note')
    expect(Lesson.exists?(lesson.id)).to be(false)
  end
end
