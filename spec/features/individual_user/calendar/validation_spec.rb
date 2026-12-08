# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'Individual user calendar validation (feature)', :individual_feature, type: :feature, js: true do
  let!(:owner) do
    register_individual_via_ui!(email: "calval-#{SecureRandom.hex(3)}@example.com", full_name: 'Cal Val')
  end
  let!(:subject_record) { setup_math_catalog_via_ui! }
  let!(:student) do
    create_student_via_ui!(
      first_name: 'Val',
      last_name: 'Kid',
      email: "val-#{SecureRandom.hex(2)}@example.com",
      price_uah: 500
    )
  end

  it 'keeps submit disabled or shows error when end time is before start' do
    before = Lesson.count
    visit calendar_path
    click_link I18n.t('app.calendar.create_lesson'), match: :first
    expect(page).to have_css('[data-calendar-target="drawerSubmit"]', wait: 10)

    expect(page).to have_css('[data-calendar-target="draftSubject"] option[value]:not([value=""])', wait: 10, visible: :all)
    subject_value = first('[data-calendar-target="draftSubject"] option[value]:not([value=""])', visible: :all)[:value]
    page.execute_script(
      "const el=document.querySelector('[data-calendar-target=\"draftSubject\"]'); el.value=arguments[0]; el.dispatchEvent(new Event('change',{bubbles:true}));",
      subject_value
    )

    expect(page).to have_css('[data-calendar-target="draftLessonType"] option[value]:not([value=""])', wait: 10, visible: :all)
    type_value = first('[data-calendar-target="draftLessonType"] option[value]:not([value=""])', visible: :all)[:value]
    page.execute_script(
      "const el=document.querySelector('[data-calendar-target=\"draftLessonType\"]'); el.value=arguments[0]; el.dispatchEvent(new Event('change',{bubbles:true}));",
      type_value
    )

    find('[data-calendar-target="studentTrigger"]').click
    within('[data-calendar-target="studentMenu"]', wait: 5) do
      find('[data-calendar-target="studentQuery"]').set('Val Kid')
      first('[data-calendar-target="studentList"] button, [data-calendar-target="studentList"] [role="option"]').click
    end

    set_input_value!('[data-calendar-target="draftDate"]', 4.days.from_now.to_date.iso8601)
    set_input_value!('[data-calendar-target="draftStart"]', '11:00')
    set_input_value!('[data-calendar-target="draftEnd"]', '10:00')

    submit = find('[data-calendar-target="drawerSubmit"]')
    if submit[:disabled] == 'true' || submit.disabled?
      expect(Lesson.count).to eq(before)
    else
      submit.click
      expect(page).to have_css('[data-calendar-target="timeError"], [data-calendar-target="formError"]', wait: 5)
      expect(Lesson.count).to eq(before)
    end
  end
end
