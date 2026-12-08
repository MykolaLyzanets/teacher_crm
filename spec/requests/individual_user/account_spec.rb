# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'Individual user account', :individual_user, type: :request do
  describe 'registration' do
    def registration_params(overrides = {})
      {
        user: {
          email: 'solo-owner@example.com',
          password: 'Secret1pass!',
          password_confirmation: 'Secret1pass!',
          full_name: 'Олена Соло'
        },
        workspace_type: 'individual',
        workspace_name: 'Ignored',
        terms: '1'
      }.deep_merge(overrides)
    end

    it 'registers owner + individual workspace + teacher profile' do
      expect do
        post user_registration_path, params: registration_params
      end.to change(User, :count).by(1)
         .and change(Workspace, :count).by(1)
         .and change(TeacherProfile, :count).by(1)

      user = User.find_by!(email: 'solo-owner@example.com')
      expect(user).to be_owner
      expect(user.workspace).to be_individual
      expect(user.workspace.name).to eq('Олена Соло')
      expect(user.teacher_profile).to be_active
      expect(user.teacher_profile.workspace).to eq(user.workspace)
      expect(response).to redirect_to(dashboard_path)
    end

    it 'rejects missing terms without creating records' do
      expect do
        post user_registration_path, params: registration_params(terms: '0')
      end.not_to change(User, :count)

      expect(response).to have_http_status(:unprocessable_entity)
      expect(response.body).to include(I18n.t('registrations.errors.terms'))
    end

    it 'rejects blank email' do
      expect do
        post user_registration_path, params: registration_params(user: { email: '' })
      end.not_to change(User, :count)

      expect(response).to have_http_status(:unprocessable_entity)
    end

    it 'rejects password mismatch' do
      expect do
        post user_registration_path, params: registration_params(
          user: { password_confirmation: 'Different1!' }
        )
      end.not_to change(User, :count)

      expect(response).to have_http_status(:unprocessable_entity)
    end
  end

  describe 'signed-in access' do
    let!(:workspace) { create_individual_workspace!(full_name: 'Access Teacher') }
    let(:owner) { workspace.owner }

    it 'opens personal dashboard without school chrome' do
      sign_in owner
      get dashboard_path

      expect(response).to have_http_status(:ok)
      expect(response.body).to include(I18n.t('app.dashboard.teacher_greeting', name: 'Access'))
      expect(response.body).not_to include(I18n.t('app.dashboard.school_title'))
    end

    it 'loads and updates own profile' do
      sign_in owner
      get profile_path
      expect(response).to have_http_status(:ok)

      patch profile_path, params: {
        first_name: 'Updated',
        last_name: 'Name',
        email: owner.email,
        phone: '+380501112233',
        timezone: 'Europe/Kyiv'
      }

      expect(response).to redirect_to(profile_path)
      teacher = owner.reload.teacher_profile
      expect(teacher.first_name).to eq('Updated')
      expect(teacher.last_name).to eq('Name')
      expect(teacher.phone).to eq('+380501112233')
    end

    it 'creates teaching subject and lesson type for the solo teacher' do
      sign_in owner
      teacher = owner.teacher_profile

      expect do
        post teacher_subjects_path(teacher_id: teacher.id), params: { name: 'English' }, as: :json
      end.to change(Subject, :count).by(1)

      subject_record = teacher.taught_subjects.find_by!(name: 'English')
      post subject_lesson_types_path(subject_id: subject_record.id), params: {
        name: 'Individual',
        kind: 'individual',
        mode: 'individual',
        defaultDurationMinutes: 60
      }, as: :json

      expect(response).to have_http_status(:created)
      expect(subject_record.lesson_types.find_by(name: 'Individual')).to be_present
    end

    it 'locks calendar teacher field for solo workspace' do
      sign_in owner
      get new_calendar_path, headers: { 'Turbo-Frame' => 'create_lesson' }

      expect(response).to have_http_status(:ok)
      expect(response.body).not_to include('data-calendar-target="teacherField"')
      expect(response.body).to match(/data-calendar-target="draftTeacher"[^>]*value="#{owner.teacher_profile.id}"/)
    end
  end

  describe 'isolation' do
    it 'does not expose another workspace student profile data' do
      own = create_individual_workspace!(full_name: 'Owner A')
      other = create_individual_workspace!(full_name: 'Owner B')
      foreign_student = create(
        :student_profile,
        workspace: other,
        teacher_profile: other.owner.teacher_profile,
        first_name: 'ForeignUnique',
        last_name: 'Isolation'
      )

      sign_in own.owner
      get student_path(id: foreign_student.id)

      expect(response).to have_http_status(:not_found)
      expect(response.body).to include(I18n.t('app.students.not_found_title'))
      expect(response.body).not_to include('ForeignUnique')
      expect(response.body).not_to include(foreign_student.user.email)
    end
  end
end
