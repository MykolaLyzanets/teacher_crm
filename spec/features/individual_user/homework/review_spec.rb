# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'Individual user homework review (feature)', :individual_feature, type: :feature, js: true do
  let!(:owner) do
    register_individual_via_ui!(email: "hwr-#{SecureRandom.hex(3)}@example.com", full_name: 'Review Owner')
  end
  let!(:subject_record) { setup_math_catalog_via_ui! }
  let!(:student) do
    create_student_via_ui!(
      first_name: 'Review',
      last_name: 'Kid',
      email: "review-kid-#{SecureRandom.hex(3)}@example.com",
      price_uah: 500
    )
  end

  it 'reviews a submitted homework from the teacher UI' do
    lesson = create_individual_lesson!(
      teacher: owner.teacher_profile,
      subject_record:,
      lesson_type: subject_record.lesson_types.first,
      student:,
      starts_at: 2.days.ago.change(hour: 11),
      status: :completed
    )
    homework = create(
      :homework,
      workspace: owner.workspace,
      teacher: owner.teacher_profile,
      lesson:,
      title: 'Submitted for review',
      students: [student]
    )
    response = homework.homework_students.first.homework_response
    expect(response.submit!(written_response: 'Done by student')).to be(true)

    visit homework_path
    expect(page).to have_content('Submitted for review', wait: 10)

    row = find('[data-homework-target="row"]', text: 'Submitted for review', wait: 10)
    within(row) do
      click_button I18n.t('app.homework.review_submission')
    end

    expect(page).to have_css('[data-homework-target="reviewModal"]:not([hidden])', wait: 10)
    find('[data-homework-target="reviewFeedback"]').set('Great work')
    find('button[data-action="homework#markReviewed"]').click

    expect(page).to have_no_css('[data-homework-target="reviewModal"]:not([hidden])', wait: 15)
    expect(response.reload).to be_reviewed
    expect(homework.reload.computed_status).to eq('reviewed')
  end
end
