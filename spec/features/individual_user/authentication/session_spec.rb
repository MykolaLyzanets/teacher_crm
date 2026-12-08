# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'Individual user session (feature)', :individual_feature, type: :feature, js: true do
  let(:password) { IndividualFeatureHelpers::PASSWORD }
  let!(:owner) do
    register_individual_via_ui!(email: "sess-#{SecureRandom.hex(3)}@example.com", full_name: 'Session Owner')
  end

  def sign_out_via_ui!
    visit dashboard_path
    find('[data-profile-menu-target="button"]').click
    find('button.app-header__logout, .app-header__logout').click
    expect(page).to have_css('body', wait: 10)
  end

  it 'signs in with valid credentials and reaches dashboard' do
    sign_out_via_ui!

    visit new_user_session_path
    fill_in 'user_email', with: owner.email
    fill_in 'user_password', with: password
    click_button I18n.t('sessions.submit')

    expect(page).to have_current_path(dashboard_path, wait: 15)
    expect(page).to have_content(/Session|Доброго/i)
  end

  it 'rejects invalid password' do
    sign_out_via_ui!

    visit new_user_session_path
    fill_in 'user_email', with: owner.email
    fill_in 'user_password', with: 'WrongPass1!'
    click_button I18n.t('sessions.submit')

    expect(page).to have_current_path(%r{/users/sign_in}, wait: 10)
    expect(User.find_by(email: owner.email)).to be_present
  end

  it 'opens forgot-password page from login' do
    sign_out_via_ui!
    visit new_user_session_path
    expect(page).to have_css('a.auth-forgot', wait: 10)
    find('a.auth-forgot').click
    expect(page).to have_current_path(new_user_password_path, wait: 10)
    expect(page).to have_field('user_email')
  end

  it 'logs out from the profile menu' do
    visit dashboard_path
    find('[data-profile-menu-target="button"]').click
    expect(page).to have_css('[data-profile-menu-target="panel"]:not([hidden])', wait: 5)
    click_button I18n.t('app.nav.log_out')
    expect(page).to have_css('body', wait: 15)
    expect(page).to have_current_path(root_path, wait: 10).or have_css('a.auth-forgot, form[data-auth-form="login"]', wait: 10)

    visit new_user_session_path
    expect(page).to have_field('user_email', wait: 10)
    expect(page).to have_button(I18n.t('sessions.submit'))
  end
end

