# frozen_string_literal: true

require 'rails_helper'

RSpec.describe Registrations::CreateOwner do
  def build_signup_user(overrides = {})
    build(:user, skip_workspace_presence: true, **overrides)
  end

  def call(user:, workspace_type: 'individual', workspace_name: '', terms: true)
    described_class.new(user:, workspace_type:, workspace_name:, terms:)
  end

  describe 'solo owner (individual workspace)' do
    describe 'positive' do
      it 'persists owner, individual workspace, and teacher profile in one transaction' do
        user = build_signup_user(full_name: 'Олена Коваль')

        expect(call(user:, terms: '1').save).to be(true)

        user.reload
        workspace = user.workspace
        teacher = user.teacher_profile

        expect(user).to be_owner
        expect(workspace).to be_individual
        expect(workspace.owner).to eq(user)
        expect(user.owned_workspace).to eq(workspace)
        expect(workspace.name).to eq('Олена Коваль')
        expect(teacher).to be_present
        expect(teacher.workspace).to eq(workspace)
        expect(teacher).to be_active
        expect(teacher.first_name).to eq('Олена')
        expect(teacher.last_name).to eq('Коваль')
        expect(teacher.display_name).to eq('Олена Коваль')
        expect(teacher.lesson_formats).to eq(%w[online])
        expect(teacher.working_days).to eq(%w[Monday Tuesday Wednesday Thursday Friday])
        expect(teacher.default_lesson_duration_minutes).to eq(60)
        expect(teacher.calendar_color).to eq('olive')
        expect(teacher).to be_contact_email
      end

      it 'names the workspace after the owner, not workspace_name from the form' do
        user = build_signup_user(full_name: 'Solo Teacher')

        expect(
          call(user:, workspace_name: 'My Fancy School Name', terms: true).save
        ).to be(true)

        expect(user.reload.workspace.name).to eq('Solo Teacher')
      end

      it 'splits a single-word full name into first_name only' do
        user = build_signup_user(full_name: 'Mononym')

        expect(call(user:).save).to be(true)
        teacher = user.reload.teacher_profile
        expect(teacher.first_name).to eq('Mononym')
        expect(teacher.last_name).to be_nil
      end

      it 'creates exactly one teacher profile for the owner' do
        user = build_signup_user

        expect { call(user:).save }.to change(User, :count).by(1)
                                                           .and change(Workspace, :count).by(1)
                                                                                         .and change(TeacherProfile,
                                                                                                     :count).by(1)
      end

      it 'accepts common truthy values for terms' do
        build_signup_user

        %w[1 true on].each do |terms|
          u = build_signup_user(email: "solo-#{terms}@example.com")
          expect(call(user: u, terms:).save).to be(true), "expected terms=#{terms.inspect} to be accepted"
        end
      end
    end

    describe 'negative' do
      it 'refuses without accepted terms' do
        user = build_signup_user

        service = call(user:, terms: false)
        expect(service.save).to be(false)
        expect(service.user.errors[:base]).to include(I18n.t('registrations.errors.terms'))
        expect(User.where(email: user.email)).not_to exist
        expect(TeacherProfile.count).to eq(0)
      end

      it 'refuses an invalid workspace_type' do
        user = build_signup_user

        service = call(user:, workspace_type: 'studio', terms: true)
        expect(service.save).to be(false)
        expect(service.user.errors[:base]).to include(I18n.t('registrations.errors.workspace_type'))
        expect(User.where(email: user.email)).not_to exist
      end

      it 'does not persist when user validations fail' do
        user = build_signup_user(full_name: '', email: 'bad')

        expect(call(user:).save).to be(false)
        expect(Workspace.count).to eq(0)
        expect(TeacherProfile.count).to eq(0)
      end

      it 'rolls back workspace and user when teacher profile cannot be saved' do
        user = build_signup_user
        allow(TeacherProfile).to receive(:create!).and_raise(ActiveRecord::RecordInvalid.new(TeacherProfile.new))

        expect(call(user:).save).to be(false)
        expect(User.where(email: user.email)).not_to exist
        expect(Workspace.count).to eq(0)
      end
    end
  end

  describe 'school owner (contrast)' do
    it 'creates a school workspace with the given name and no teacher profile' do
      user = build_signup_user(full_name: 'School Owner')

      expect(
        call(user:, workspace_type: 'school', workspace_name: 'Danlio Academy', terms: true).save
      ).to be(true)

      user.reload
      expect(user.workspace).to be_school
      expect(user.workspace.name).to eq('Danlio Academy')
      expect(user.teacher_profile).to be_nil
    end

    it 'requires workspace_name for school' do
      user = build_signup_user

      service = call(user:, workspace_type: 'school', workspace_name: '', terms: true)
      expect(service.save).to be(false)
      expect(service.user.errors[:base]).to include(I18n.t('registrations.errors.workspace_name'))
    end
  end
end
