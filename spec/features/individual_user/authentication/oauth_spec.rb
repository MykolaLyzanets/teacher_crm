# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'Individual user Google OAuth (feature)', :individual_feature, type: :feature, js: true do
  let(:oauth_email) { "google-ind-#{SecureRandom.hex(3)}@example.com" }

  before do
    OmniAuth.config.test_mode = true
    OmniAuth.config.mock_auth[:google_oauth2] = OmniAuth::AuthHash.new(
      provider: 'google_oauth2',
      uid: "uid-#{SecureRandom.hex(4)}",
      info: {
        email: oauth_email,
        name: 'Google Solo',
        first_name: 'Google',
        last_name: 'Solo'
      }
    )
  end

  after do
    OmniAuth.config.mock_auth[:google_oauth2] = nil
  end

  it 'registers via Google OAuth and lands on the dashboard' do
    visit new_user_registration_path
    expect(page).to have_css('form[action*="/users/auth/google_oauth2"] button[data-auth-social="google"]', wait: 10)

    find('form[action*="/users/auth/google_oauth2"] button[data-auth-social="google"]').click

    using_wait_time(15) do
      if page.current_path == new_user_registration_path || page.current_path&.include?('sign_up')
        # Fallback for drivers that skip OmniAuth request-phase short-circuit: hit authorize directly.
        visit user_google_oauth2_omniauth_authorize_path(workspace_type: 'individual', terms: '1')
      end
      expect(page).to have_current_path(dashboard_path)
    end

    user = User.find_by!(email: oauth_email)
    expect(user.workspace).to be_individual
    expect(user).to be_owner
    expect(user.provider).to eq('google_oauth2')
    expect(user.teacher_profile).to be_present
  end
end
