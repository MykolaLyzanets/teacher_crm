# frozen_string_literal: true

module Teachers
  class Create
    include Photo
    extend ActiveModel::Naming
    extend ActiveModel::Translation

    def initialize(workspace:, actor:, params:)
      @workspace = workspace
      @actor = actor
      @params = params
    end

    attr_reader :user, :teacher_profile, :errors

    def save
      @errors = ActiveModel::Errors.new(self)
      build_records
      validate
      return false if errors.any? || user.errors.any? || teacher_profile.errors.any?

      persist
      true
    rescue ActiveRecord::RecordInvalid => e
      errors.merge!(e.record.errors)
      false
    end

    def error_messages
      (
        errors.full_messages +
        Array(user&.errors&.full_messages) +
        Array(teacher_profile&.errors&.full_messages)
      ).uniq
    end

    private

    attr_reader :workspace, :actor, :params

    def build_records
      password = User.generate_password
      @user = User.new(
        email: params[:email].to_s.strip,
        full_name: resolved_full_name,
        role: :teacher,
        workspace:,
        password:,
        password_confirmation: password
      )
      @teacher_profile = TeacherProfile.new(profile_attrs)
      teacher_profile.user = user
      teacher_profile.workspace = workspace
      Teachers::CompensationSetup.apply!(teacher_profile, params[:compensation_setup])
    end

    def validate
      user.errors.add(:email, :blank) if user.email.blank?
      teacher_profile.errors.add(:first_name, :blank) if teacher_profile.first_name.blank?
      teacher_profile.errors.add(:last_name, :blank) if teacher_profile.last_name.blank?
      validate_photo!
      validate_compensation!
    end

    def persist
      User.transaction do
        user.save!
        persist_photo
        teacher_profile.save!
        persist_lesson_catalog
      end
      invite_user if send_invitation?
    end

    def persist_lesson_catalog
      parsed_lesson_catalog.each do |entry|
        name = entry[:name].to_s.strip
        next if name.blank?

        subject = teacher_profile.taught_subjects.create!(name:, is_active: true)
        Array(entry[:lessonTypes] || entry[:lesson_types]).each do |type_entry|
          attrs = type_entry.to_h.with_indifferent_access
          type_name = attrs[:name].to_s.strip
          next if type_name.blank?

          kind = attrs[:kind].to_s.presence_in(LessonType.kinds.keys) || 'individual'
          mode = attrs[:mode].to_s.presence_in(LessonType.modes.keys) || 'individual'
          duration = integer_or_nil(attrs[:defaultDurationMinutes] || attrs[:default_duration_minutes]) || 60
          flag = attrs.key?(:isActive) ? attrs[:isActive] : attrs[:is_active]
          active = flag.nil? ? true : ActiveModel::Type::Boolean.new.cast(flag)

          subject.lesson_types.create!(
            name: type_name,
            kind:,
            mode:,
            default_duration_minutes: duration,
            is_active: active
          )
        end
      end
    end

    def parsed_lesson_catalog
      raw = params[:lesson_catalog]
      return [] if raw.blank?

      data = raw.is_a?(String) ? JSON.parse(raw) : raw
      Array(data).first(30).map { |item| item.to_h.with_indifferent_access }
    rescue JSON::ParserError, TypeError
      []
    end

    def invite_user
      # Mail is not configured yet; invitations are a no-op.
    end

    def send_invitation?
      return false unless ActiveModel::Type::Boolean.new.cast(params[:invite_to_workspace])

      params[:invitation_timing].to_s != 'create_pending'
    end

    def resolved_full_name
      display = params[:display_name].to_s.strip
      return display if display.present?

      [params[:first_name], params[:last_name]].map { |part| part.to_s.strip }.compact_blank.join(' ')
    end

    def profile_attrs
      {
        first_name: params[:first_name].to_s.strip,
        last_name: params[:last_name].to_s.strip,
        display_name: params[:display_name].to_s.strip.presence,
        job_title: params[:job_title].to_s.strip.presence,
        status: params[:status].presence || default_status,
        phone: params[:phone].to_s.strip.presence,
        preferred_contact_method: params[:preferred_contact_method].presence || 'email',
        timezone: params[:timezone].presence || TeacherProfile::DEFAULT_TIMEZONE,
        location: params[:location].to_s.strip.presence,
        subjects: Array(params[:subjects]).compact_blank,
        experience_years: integer_or_nil(params[:experience_years]),
        bio: params[:bio].to_s.strip.presence,
        languages: Array(params[:languages]).compact_blank,
        tags: Array(params[:tags]).compact_blank,
        **availability_fields,
        default_lesson_duration_minutes: lesson_duration_minutes,
        max_lessons_per_day: integer_or_nil(params[:max_lessons_per_day]),
        default_meeting_link: params[:default_meeting_link].to_s.strip.presence,
        calendar_color: params[:calendar_color].presence || 'olive',
        notes: params[:notes].to_s.strip.presence,
        senior_teacher: senior_teacher_enabled?
      }
    end

    def senior_teacher_enabled?
      return false if !actor&.owner?
      return false if !params.key?(:senior_teacher)

      ActiveModel::Type::Boolean.new.cast(params[:senior_teacher])
    end

    def default_status
      ActiveModel::Type::Boolean.new.cast(params[:invite_to_workspace]) ? 'invited' : 'active'
    end

    def availability_fields
      slots = TeacherAvailability.parse_slots(params[:availability_slots])
      legacy = TeacherAvailability.derive_legacy(slots)
      fields = {
        working_days: legacy[:working_days],
        working_hours: legacy[:working_hours],
        lesson_formats: legacy[:lesson_formats]
      }
      fields[:availability_slots] = slots if TeacherProfile.column_names.include?('availability_slots')
      fields
    end

    def lesson_duration_minutes
      default = TeacherProfile::DEFAULT_LESSON_DURATION_MINUTES
      if params[:duration_preset].to_s == 'custom'
        integer_or_nil(params[:custom_duration]) || default
      else
        integer_or_nil(params[:duration_preset].presence || params[:default_lesson_duration_minutes]) || default
      end
    end

    def integer_or_nil(value)
      return if value.blank?

      Integer(value)
    rescue ArgumentError, TypeError
      nil
    end

    def validate_compensation!
      Teachers::CompensationSetup.validation_errors(params[:compensation_setup]).each do |message|
        errors.add(:base, message)
      end
    end
  end
end
