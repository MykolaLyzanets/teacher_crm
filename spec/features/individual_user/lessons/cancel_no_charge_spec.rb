# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'Individual user cancel without charge (feature)', :individual_feature, type: :feature, js: true do
  let!(:owner) do
    register_individual_via_ui!(email: "noc-#{SecureRandom.hex(3)}@example.com", full_name: 'No Charge')
  end
  let!(:subject_record) { setup_math_catalog_via_ui! }
  let!(:student) do
    create_student_via_ui!(
      first_name: 'Free',
      last_name: 'Cancel',
      email: "free-#{SecureRandom.hex(2)}@example.com",
      price_uah: 500
    )
  end

  before { ensure_uah_currency! }

  it 'cancels a lesson without charging the student' do
    top_up_student_via_ui!(student, amount_uah: 1000)
    before_balance = balance_for(student.reload)
    lesson = create_lesson_via_calendar_ui!(student:, date: 6.days.from_now.to_date.iso8601)

    cancel_lesson_via_ui!(lesson, charge: false)
    expect(lesson.reload).to be_cancelled
    expect(balance_for(student.reload)).to eq(before_balance)
    expect(StudentTransaction.transaction_cancellation_charge.where(lesson_id: lesson.id)).not_to exist
  end
end
