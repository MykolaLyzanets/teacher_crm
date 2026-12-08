# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'Individual user dashboard and shell navigation (feature)', :individual_feature, type: :feature, js: true do
  let!(:owner) do
    register_individual_via_ui!(email: "dash-#{SecureRandom.hex(3)}@example.com", full_name: 'Dash Owner')
  end

  it 'shows teacher dashboard and hides school teachers nav' do
    visit dashboard_path
    expect(page).to have_content(I18n.t('app.dashboard.teacher_greeting', name: 'Dash'))
    expect(page).not_to have_content(I18n.t('app.dashboard.school_title'))
    within('.app-sidebar__nav', match: :first) do
      expect(page).not_to have_link(I18n.t('app.nav.teachers'))
      expect(page).to have_link(I18n.t('app.nav.students'))
      expect(page).to have_link(I18n.t('app.nav.calendar'))
      expect(page).to have_link(I18n.t('app.nav.lessons'))
      expect(page).to have_link(I18n.t('app.nav.homework'))
      expect(page).to have_link(I18n.t('app.nav.payments'))
      expect(page).to have_link(I18n.t('app.nav.reports'))
      expect(page).to have_link(I18n.t('app.nav.messages'))
    end
  end

  it 'navigates primary sidebar destinations' do
    visit dashboard_path
    click_link I18n.t('app.nav.students'), match: :first
    expect(page).to have_current_path(students_path, wait: 10)

    click_link I18n.t('app.nav.calendar'), match: :first
    expect(page).to have_current_path(calendar_path, wait: 10)

    click_link I18n.t('app.nav.lessons'), match: :first
    expect(page).to have_current_path(lessons_path, wait: 10)

    click_link I18n.t('app.nav.homework'), match: :first
    expect(page).to have_current_path(homework_path, wait: 10)

    click_link I18n.t('app.nav.payments'), match: :first
    expect(page).to have_current_path(payments_path, wait: 10)
  end

  it 'opens reports and messages placeholders and returns via dashboard link' do
    visit reports_path
    expect(page).to have_content(I18n.t('app.common.coming_soon'))
    click_link I18n.t('app.pages.back_dashboard')
    expect(page).to have_current_path(dashboard_path, wait: 10)

    visit messages_path
    expect(page).to have_content(I18n.t('app.common.coming_soon'))
    click_link I18n.t('app.pages.back_dashboard')
    expect(page).to have_current_path(dashboard_path, wait: 10)
  end

  it 'opens profile menu, notifications empty state, and language switch' do
    visit dashboard_path
    find('[data-notifications-target="button"]').click
    expect(page).to have_content(I18n.t('app.header.notifications_empty'), wait: 5)

    find('[data-profile-menu-target="button"]').click
    expect(page).to have_link(I18n.t('app.nav.my_profile'))
    expect(page).to have_link(I18n.t('app.nav.settings'))

    within('.lang-switch', match: :first) do
      click_link 'EN'
    end
    expect(page).to have_css('.lang-switch a.is-active', text: 'EN', wait: 10)
  end

  it 'links to calendar from dashboard empty next-lesson state' do
    visit dashboard_path
    click_link I18n.t('app.dashboard.open_calendar')
    expect(page).to have_current_path(calendar_path, wait: 10)
  end
end
