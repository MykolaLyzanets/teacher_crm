# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'Solo owner registration' do
  def registration_params(overrides = {})
    {
      user: {
        email: 'new-solo@example.com',
        password: 'Secret1pass!',
        password_confirmation: 'Secret1pass!',
        full_name: 'Іван Соло'
      },
      workspace_type: 'individual',
      workspace_name: 'Ignored Name',
      terms: '1'
    }.deep_merge(overrides)
  end

  it 'signs up an individual owner with teacher profile via HTTP' do
    expect do
      post user_registration_path, params: registration_params
    end.to change(User, :count).by(1)
                               .and change(Workspace, :count).by(1)
                                                             .and change(TeacherProfile, :count).by(1)

    expect(response).to redirect_to(dashboard_path)

    user = User.find_by!(email: 'new-solo@example.com')
    expect(user).to be_owner
    expect(user.workspace).to be_individual
    expect(user.workspace.name).to eq('Іван Соло')
    expect(user.teacher_profile).to be_active
    expect(user.teacher_profile.first_name).to eq('Іван')
  end

  it 're-renders sign-up when terms are missing' do
    expect do
      post user_registration_path, params: registration_params(terms: '0')
    end.not_to change(User, :count)

    expect(response).to have_http_status(:unprocessable_entity)
    expect(response.body).to include(I18n.t('registrations.errors.terms'))
  end

  it 'does not create a teacher profile for school registration' do
    params = registration_params(
      user: { email: 'school-owner@example.com' },
      workspace_type: 'school',
      workspace_name: 'Nova School'
    )

    expect do
      post user_registration_path, params:
    end.not_to change(TeacherProfile, :count)

    user = User.find_by!(email: 'school-owner@example.com')
    expect(user.workspace).to be_school
    expect(user.teacher_profile).to be_nil
  end
end
