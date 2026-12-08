# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'Individual user profile settings (feature)', :individual_feature, type: :feature, js: true do
  let!(:owner) do
    register_individual_via_ui!(email: "prof2-#{SecureRandom.hex(3)}@example.com", full_name: 'Profile Two')
  end

  it 'updates timezone through the profile form' do
    visit profile_path
    expect(page).to have_css('#my-profile-form select[name="timezone"]', wait: 10)

    find('#my-profile-form input[name="first_name"]').set('Profile')
    find('#my-profile-form input[name="last_name"]').set('Two')
    find('#my-profile-form select[name="timezone"]').find('option[value="Europe/London"]').select_option
    expect(find('#my-profile-form select[name="timezone"]').value).to eq('Europe/London')

    find('button[form="my-profile-form"]').click
    expect(page).to have_current_path(profile_path, wait: 10)
    expect(page).to have_select('timezone', selected: 'Europe/London', wait: 5)

    teacher = owner.reload.teacher_profile
    expect(teacher.timezone).to eq('Europe/London')
  end

  it 'updates email on the profile form' do
    new_email = "prof-email-#{SecureRandom.hex(3)}@example.com"
    visit profile_path
    find('#my-profile-form input[name="first_name"]').set('Profile')
    find('#my-profile-form input[name="last_name"]').set('Two')
    find('#my-profile-form input[name="email"]').set(new_email)
    find('button[form="my-profile-form"]').click

    expect(page).to have_current_path(profile_path, wait: 10)
    expect(page).to have_field('email', with: new_email, wait: 5)
    expect(owner.reload.email).to eq(new_email)
  end

  it 'does not offer a multi-currency selector on the profile form' do
    visit profile_path
    expect(page).to have_css('#my-profile-form', wait: 10)
    expect(page).to have_no_css('select[name="default_lesson_currency"]')
    expect(page).to have_no_field('default_lesson_currency')
  end
end
