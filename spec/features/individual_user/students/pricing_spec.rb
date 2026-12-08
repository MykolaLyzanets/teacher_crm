# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'Individual user student pricing (feature)', :individual_feature, type: :feature, js: true do
  let!(:owner) do
    register_individual_via_ui!(email: "price-#{SecureRandom.hex(3)}@example.com", full_name: 'Price Owner')
  end

  it 'adds lesson pricing while creating a student after catalog setup' do
    setup_math_catalog_via_ui!
    student = create_student_via_ui!(
      first_name: 'Priced',
      last_name: 'Kid',
      email: "priced-#{SecureRandom.hex(2)}@example.com",
      price_uah: 750
    )

    expect(StudentLessonTypePrice.where(student_id: student.id).count).to be >= 1
    expect(StudentLessonTypePrice.where(student_id: student.id).first.price_cents).to eq(75_000)
  end
end
