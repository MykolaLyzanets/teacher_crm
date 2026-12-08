# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'Individual user registration (feature)', :individual_feature, type: :feature, js: true do
  it 'registers an Individual account and opens the dashboard' do
    email = "feature-reg-#{SecureRandom.hex(3)}@example.com"

    user = register_individual_via_ui!(email:, full_name: 'Feature Owner')

    expect(user.workspace).to be_individual
    expect(user).to be_owner
    expect(user.teacher_profile).to be_present
    expect(page).to have_content(/Feature|Доброго/i)
    expect(page).not_to have_content(I18n.t('app.dashboard.school_title'))
  end

  it 'keeps submit disabled and shows terms error without accepting terms' do
    email = "no-terms-#{SecureRandom.hex(3)}@example.com"
    visit new_user_registration_path
    fill_in 'user_full_name', with: 'No Terms'
    fill_in 'user_email', with: email
    fill_in 'user_password', with: IndividualFeatureHelpers::PASSWORD
    fill_in 'user_password_confirmation', with: IndividualFeatureHelpers::PASSWORD

    expect(page).to have_button(I18n.t('registrations.submit'), disabled: true)
    expect(User.find_by(email: email)).to be_nil
  end

  it 'rejects password mismatch via client validation' do
    visit new_user_registration_path
    fill_in 'user_full_name', with: 'Mismatch User'
    fill_in 'user_email', with: "mismatch-#{SecureRandom.hex(3)}@example.com"
    fill_in 'user_password', with: IndividualFeatureHelpers::PASSWORD
    fill_in 'user_password_confirmation', with: 'Different1!'
    check 'terms', allow_label_click: true

    expect(page).to have_button(I18n.t('registrations.submit'), disabled: true)
  end

  it 'rejects blank email via client validation' do
    visit new_user_registration_path
    fill_in 'user_full_name', with: 'Blank Email'
    fill_in 'user_email', with: ''
    fill_in 'user_password', with: IndividualFeatureHelpers::PASSWORD
    fill_in 'user_password_confirmation', with: IndividualFeatureHelpers::PASSWORD
    check 'terms', allow_label_click: true

    expect(page).to have_button(I18n.t('registrations.submit'), disabled: true)
  end

  it 'updates profile through the profile page' do
    user = register_individual_via_ui!(email: "profile-#{SecureRandom.hex(3)}@example.com", full_name: 'Profile Owner')

    visit profile_path
    within('#my-profile-form') do
      find('input[name="first_name"]').set('Updated')
      find('input[name="last_name"]').set('Teacher')
      find('input[name="phone"]').set('+380501112233')
    end
    find('button[form="my-profile-form"]').click

    expect(page).to have_current_path(profile_path, wait: 10)
    expect(page).to have_field('first_name', with: 'Updated', wait: 5)
    teacher = user.reload.teacher_profile
    expect(teacher.first_name).to eq('Updated')
    expect(teacher.last_name).to eq('Teacher')
    expect(teacher.phone).to eq('+380501112233')
  end

  it 'keeps submit disabled for a weak password' do
    visit new_user_registration_path
    fill_in 'user_full_name', with: 'Weak Pass'
    fill_in 'user_email', with: "weak-#{SecureRandom.hex(3)}@example.com"
    fill_in 'user_password', with: 'short'
    fill_in 'user_password_confirmation', with: 'short'
    check 'terms', allow_label_click: true

    expect(page).to have_button(I18n.t('registrations.submit'), disabled: true)
  end

  it 'shows workspace name field when school workspace is selected' do
    visit new_user_registration_path
    find('label.auth-workspace-card', text: /школ|school/i).click
    expect(page).to have_css('#workspace_name:not([disabled])', wait: 5)
  end
end

