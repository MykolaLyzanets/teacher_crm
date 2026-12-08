# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'Individual user settings and isolation (feature)', :individual_feature, type: :feature, js: true do
  it 'sets up lesson catalog and keeps calendar teacher filter locked for solo owner' do
    register_individual_via_ui!(email: "set-#{SecureRandom.hex(3)}@example.com", full_name: 'Settings Owner')
    setup_math_catalog_via_ui!

    expect(Subject.find_by(name: 'Math')).to be_present
    expect(LessonType.joins(:subject).where(subjects: { name: 'Math' })).to exist

    visit calendar_path
    click_link I18n.t('app.calendar.create_lesson'), match: :first
    expect(page).to have_css('[data-calendar-target="draftTeacher"]', visible: :all, wait: 10)
    expect(page).not_to have_css('[data-calendar-target="teacherField"]', wait: 2)
  end

  it 'shows payments page with only own students' do
    owner = register_individual_via_ui!(email: "pay-iso-#{SecureRandom.hex(3)}@example.com", full_name: 'Pay Iso')
    create_student_via_ui!(
      first_name: 'VisiblePay',
      last_name: 'A',
      email: "vis-#{SecureRandom.hex(3)}@example.com"
    )
    foreign = create_individual_workspace!(full_name: 'Other Pay')
    create_individual_student!(
      workspace: foreign,
      teacher: foreign.owner.teacher_profile,
      index: 1,
      first_name: 'HiddenPay'
    )

    visit payments_path
    click_button I18n.t('app.payments.tab_balances')
    expect(page).to have_content('VisiblePay')
    expect(page).not_to have_content('HiddenPay')
    expect(owner.workspace).to be_individual
  end
end
