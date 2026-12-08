# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'Individual user double-charge prevention (feature)', :individual_feature, type: :feature, js: true do
  let!(:owner) do
    register_individual_via_ui!(email: "dbl-#{SecureRandom.hex(3)}@example.com", full_name: 'Double Charge')
  end
  let!(:subject_record) { setup_math_catalog_via_ui! }
  let!(:student) do
    create_student_via_ui!(
      first_name: 'Charge',
      last_name: 'Kid',
      email: "charge-#{SecureRandom.hex(3)}@example.com",
      price_uah: 500
    )
  end

  before { ensure_uah_currency! }

  it 'creates only one lesson charge when complete is submitted twice' do
    lesson = create_lesson_via_calendar_ui!(student:, date: 2.days.ago.to_date.iso8601)
    visit complete_dialog_lesson_path(id: lesson.id)
    expect(page).to have_css('[data-lesson-outcome-target="submit"]', wait: 10)

    if page.has_css?('[data-lesson-outcome-target="confirmNegative"]', wait: 2)
      checkbox = find('[data-lesson-outcome-target="confirmNegative"]', visible: :all)
      page.execute_script(
        "arguments[0].checked = true; arguments[0].dispatchEvent(new Event('change', { bubbles: true }));",
        checkbox.native
      )
    end

    page.execute_script(<<~JS)
      const btn = document.querySelector('[data-lesson-outcome-target="submit"]');
      btn.click();
      btn.click();
    JS

    deadline = Process.clock_gettime(Process::CLOCK_MONOTONIC) + 15
    loop do
      break if lesson.reload.completed?
      break if Process.clock_gettime(Process::CLOCK_MONOTONIC) > deadline

      sleep 0.3
    end
    expect(lesson.reload).to be_completed

    visit complete_dialog_lesson_path(id: lesson.id)
    if page.has_css?('[data-lesson-outcome-target="submit"]', wait: 3)
      if page.has_css?('[data-lesson-outcome-target="confirmNegative"]', wait: 1)
        checkbox = find('[data-lesson-outcome-target="confirmNegative"]', visible: :all)
        page.execute_script(
          "arguments[0].checked = true; arguments[0].dispatchEvent(new Event('change', { bubbles: true }));",
          checkbox.native
        )
      end
      find('[data-lesson-outcome-target="submit"]').click
      sleep 0.5
    end

    expect(StudentTransaction.transaction_lesson_charge.where(lesson_id: lesson.id).count).to eq(1)
    expect(TeacherEarning.where(lesson_id: lesson.id).count).to eq(1)
    expect(balance_for(student)).to eq(-50_000)
  end
end
