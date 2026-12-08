# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'Individual user homework (feature)', :individual_feature, type: :feature, js: true do
  let!(:owner) do
    register_individual_via_ui!(email: "hw-#{SecureRandom.hex(3)}@example.com", full_name: 'Homework Owner')
  end
  let!(:subject_record) { setup_math_catalog_via_ui! }
  let!(:student) do
    create_student_via_ui!(
      first_name: 'Hw',
      last_name: 'Kid',
      email: "hw-kid-#{SecureRandom.hex(3)}@example.com",
      price_uah: 500
    )
  end
  let!(:lesson) do
    create_lesson_via_calendar_ui!(student:, date: 2.days.ago.to_date.iso8601).tap do |record|
      complete_lesson_via_ui!(record)
      expect(record.reload).to be_completed
    end
  end

  it 'assigns homework from the homework page and shows it for the student' do
    visit homework_path
    first('button[data-action="homework#openAdd"]').click
    expect(page).to have_css('[data-homework-target="selectModal"]:not([hidden]), .homework-page__lesson-btn', wait: 10)

    find('button.homework-page__lesson-btn', match: :first).click
    expect(page).to have_css('[data-homework-target="formSubmit"]', wait: 10)

    find('[data-homework-target="formName"]').set('Feature HW 1')
    find('[data-homework-target="formInstructions"]').set('Do exercises')
    due = 1.week.from_now.to_date.iso8601
    due_field = find('[data-homework-target="formDueDate"]')
    due_field.set(due)
    page.execute_script(
      "arguments[0].value=arguments[1]; arguments[0].dispatchEvent(new Event('input',{bubbles:true})); arguments[0].dispatchEvent(new Event('change',{bubbles:true}));",
      due_field.native,
      due
    )

    before = Homework.count
    find('[data-homework-target="formSubmit"]').click
    using_wait_time(10) do
      error = page.first('[data-homework-target="formError"], [data-homework-target="formDueError"]', wait: 1) rescue nil
      raise "Homework save UI error: #{error.text}" if error&.text.present? && Homework.count == before
    end
    expect(Homework.count).to be > before

    hw = Homework.order(:id).last
    expect(hw.title).to eq('Feature HW 1')
    expect(hw.teacher_id).to eq(owner.teacher_profile.id)

    visit student_path(id: student.id, tab: 'homework')
    expect(page).to have_content('Feature HW 1')
  end
end
