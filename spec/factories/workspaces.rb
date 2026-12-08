# frozen_string_literal: true

FactoryBot.define do
  factory :workspace do
    sequence(:name) { |n| "Workspace #{n}" }
    workspace_type { :school }
    owner factory: %i[user owner]

    after(:create) do |workspace|
      owner = workspace.owner
      next if owner.workspace_id == workspace.id

      owner.update!(workspace:, skip_workspace_presence: true)
    end

    trait :individual do
      workspace_type { :individual }

      after(:create) do |workspace|
        owner = workspace.owner
        next if owner.teacher_profile.present?

        parts = owner.full_name.to_s.strip.split(/\s+/, 2)
        TeacherProfile.create!(
          user: owner,
          workspace:,
          first_name: parts[0].presence || 'Owner',
          last_name: parts[1],
          display_name: owner.full_name,
          status: :active,
          preferred_contact_method: :email,
          default_lesson_duration_minutes: 60,
          calendar_color: :olive,
          working_days: %w[Monday Tuesday Wednesday Thursday Friday],
          lesson_formats: %w[online],
          timezone: TeacherProfile::DEFAULT_TIMEZONE
        )
      end
    end
  end
end
