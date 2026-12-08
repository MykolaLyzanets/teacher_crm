# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'Individual user dashboard widgets (feature)', :individual_feature, type: :feature, js: true do
  let!(:owner) do
    register_individual_via_ui!(email: "dashw-#{SecureRandom.hex(3)}@example.com", full_name: 'Dash Widget')
  end
  let!(:subject_record) { setup_math_catalog_via_ui! }
  let!(:student) do
    create_student_via_ui!(
      first_name: 'Widget',
      last_name: 'Kid',
      email: "widget-#{SecureRandom.hex(3)}@example.com",
      price_uah: 500
    )
  end

  it 'shows next-lesson CTAs when an upcoming lesson is seeded for today' do
    starts = Time.zone.now.change(sec: 0) + 2.hours
    create_individual_lesson!(
      teacher: owner.teacher_profile,
      subject_record:,
      lesson_type: subject_record.lesson_types.first,
      student:,
      starts_at: starts,
      status: :confirmed
    ).tap do |lesson|
      lesson.update!(meeting_link: 'https://meet.example.com/widget-lesson')
    end

    visit dashboard_path
    expect(page).to have_content(student.first_name, wait: 10)
    expect(page).to have_link(I18n.t('app.dashboard.join_lesson'), href: 'https://meet.example.com/widget-lesson')
    expect(page).to have_link(I18n.t('app.dashboard.view_lesson'), href: lessons_path)
    expect(page).to have_link(I18n.t('app.students.title'), href: students_path)
  end

  it 'shows homework review CTA when a submitted homework exists' do
    lesson = create_individual_lesson!(
      teacher: owner.teacher_profile,
      subject_record:,
      lesson_type: subject_record.lesson_types.first,
      student:,
      starts_at: 2.days.ago.change(hour: 10),
      status: :completed
    )
    homework = create(
      :homework,
      workspace: owner.workspace,
      teacher: owner.teacher_profile,
      lesson:,
      title: 'Review Widget HW',
      students: [student]
    )
    response = homework.homework_students.first.homework_response
    expect(response.submit!(written_response: 'My answers')).to be(true)

    visit dashboard_path
    expect(page).to have_content('Review Widget HW', wait: 10)
    expect(page).to have_link(I18n.t('app.dashboard.review'), href: homework_path)
    click_link I18n.t('app.dashboard.review'), match: :first
    expect(page).to have_current_path(homework_path, wait: 10)
  end
end
