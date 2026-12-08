# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'Individual user password reset (feature)', :individual_feature, type: :feature, js: true do
  before do
    ActionMailer::Base.default_url_options = { host: 'example.com', locale: I18n.default_locale }
    Rails.application.routes.default_url_options[:host] = 'example.com'
    Rails.application.routes.default_url_options.delete(:locale)
  end

  def sign_out_via_ui!
    visit dashboard_path
    find('[data-profile-menu-target="button"]').click
    find('button.app-header__logout, .app-header__logout').click
    expect(page).to have_current_path(root_path, wait: 15).or have_current_path(new_user_session_path, wait: 15)
    visit new_user_session_path
    expect(page).to have_css('form[data-auth-form="login"], form.auth-fields', wait: 10)
  end

  def submit_reset!(email)
    visit new_user_password_path
    expect(page).to have_css('h1', text: /#{I18n.t('passwords.heading')}/i, wait: 10)
    expect(page).to have_field('user_email', wait: 10)
    fill_in 'user_email', with: email
    form = find('form.auth-fields')
    page.execute_script("arguments[0].setAttribute('data-turbo', 'false')", form.native)
    find('input.auth-submit[type="submit"]').click
  end

  it 'accepts a known email on the reset form' do
    owner = register_individual_via_ui!(email: "pw-#{SecureRandom.hex(3)}@example.com", full_name: 'Reset Owner')
    sign_out_via_ui!

    submit_reset!(owner.email)
    expect(page).to have_current_path(%r{/users/sign_in}, wait: 15)
    expect(owner.reload.reset_password_sent_at).to be_present
  end

  it 'does not reveal whether an unknown email exists' do
    submit_reset!("missing-#{SecureRandom.hex(4)}@example.com")
    expect(page).to have_no_content(/не знайден|not found|doesn't exist|не існує/i)
    expect(page).to have_css('body')
  end
end
