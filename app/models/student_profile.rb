# frozen_string_literal: true

class StudentProfile < ApplicationRecord
  STATUSES = { active: 0, trial: 1, paused: 2, archived: 3 }.freeze
  LEARNER_TYPES = { adult: 0, child: 1 }.freeze
  PREFERRED_CONTACT_METHODS = { email: 0, phone: 1, telegram: 2, viber: 3, whatsapp: 4 }.freeze
  MESSENGER_CONTACT_METHODS = %w[telegram viber whatsapp].freeze
  BOOKABLE_STATUSES = %w[active trial].freeze
  GENDERS = %w[female male non_binary prefer_not].freeze
  RELATIONSHIPS = %w[mother father parent guardian other].freeze
  LOCATIONS = %w[online in_person hybrid].freeze

  enum status: STATUSES
  enum learner_type: LEARNER_TYPES, _prefix: :learner
  enum preferred_contact_method: PREFERRED_CONTACT_METHODS, _prefix: :preferred_contact

  mount_uploader :photo, ImageUploader

  belongs_to :user, inverse_of: :student_profile
  belongs_to :workspace, inverse_of: :student_profiles
  belongs_to :teacher_profile, foreign_key: :teacher_id, optional: true, inverse_of: :student_profiles
  belongs_to :assigned_by_user, class_name: 'User', foreign_key: :assigned_by, optional: true,
                                inverse_of: :assigned_student_profiles
  has_and_belongs_to_many :lessons, join_table: :lessons_students, foreign_key: :student_id,
                                    association_foreign_key: :lesson_id
  has_many :homework_students, foreign_key: :student_id, inverse_of: :student, dependent: :destroy
  has_many :homeworks, through: :homework_students
  has_many :material_students, foreign_key: :student_id, inverse_of: :student, dependent: :destroy
  has_many :materials, through: :material_students
  has_many :student_transactions, dependent: :restrict_with_error, inverse_of: :student_profile
  has_many :teacher_earnings, dependent: :restrict_with_error, inverse_of: :student_profile
  has_many :student_lesson_type_prices, foreign_key: :student_id, dependent: :destroy,
                                       inverse_of: :student_profile
  has_many :student_notes, foreign_key: :student_id, dependent: :destroy, inverse_of: :student_profile

  validates :first_name, presence: true
  validates :user_id, uniqueness: true
  validates :gender, inclusion: { in: GENDERS }, allow_blank: true
  validates :relationship, inclusion: { in: RELATIONSHIPS }, allow_blank: true
  validates :emergency_relationship, inclusion: { in: RELATIONSHIPS }, allow_blank: true
  validates :location_preference, inclusion: { in: LOCATIONS }, allow_blank: true
  validate :user_matches_workspace
  validate :teacher_matches_workspace

  scope :kept, -> { where(deleted_at: nil) }
  scope :bookable, -> { where(status: BOOKABLE_STATUSES) }

  def self.bookable_status?(value)
    BOOKABLE_STATUSES.include?(value.to_s)
  end

  def self.parent_attrs_for(attrs, learner_type:)
    return attrs if learner_type.to_s == 'child'

    attrs.merge(parent_name: nil, relationship: nil, parent_email: nil, parent_phone: nil)
  end

  def self.messenger_contact?(method)
    MESSENGER_CONTACT_METHODS.include?(method.to_s)
  end

  def self.sanitize_contact_value(method, value)
    cleaned = value.to_s.strip.presence
    return cleaned if messenger_contact?(method)
    return if method.to_s == 'email'
    return if method.to_s == 'phone'

    nil
  end

  def bookable?
    self.class.bookable_status?(status)
  end

  def self.optional_date(value)
    raw = value.to_s.strip
    return if raw.blank?

    Date.iso8601(raw)
  rescue ArgumentError, TypeError
    nil
  end

  def self.location_preference_from_slots(slots)
    modes = Array(slots).filter_map do |row|
      format = row.with_indifferent_access[:format].to_s
      next if format.blank? || format == 'any'

      format if LOCATIONS.include?(format)
    end.uniq
    return 'online' if modes.empty?
    if modes.include?('hybrid') || (modes.include?('online') && modes.include?('in_person'))
      return 'hybrid'
    end

    modes.first
  end

  def self.lesson_schedule_preferences(params)
    slots = TeacherAvailability.parse_slots(params[:preferred_availability_slots])
    {
      preferred_availability_slots: slots,
      preferred_days: TeacherAvailability.days_from_slots(slots),
      preferred_time_notes: TeacherAvailability.time_notes_from_slots(slots),
      location_preference: location_preference_from_slots(slots)
    }
  end

  def display_label
    preferred_name.presence || [first_name, last_name].compact_blank.join(' ').presence || 'Student'
  end

  def photo_url
    photo.url if photo.present?
  end

  def assign_to!(teacher_profile, assigned_by:)
    unless workspace_id == teacher_profile.workspace_id
      raise ArgumentError, 'student and teacher must belong to the same workspace'
    end

    update!(
      teacher_profile:,
      assigned_at: Time.current,
      assigned_by: assigner_id(assigned_by),
      assignment_revision: assignment_revision.to_i + 1
    )
  end

  def unassign!
    update!(
      teacher_profile: nil,
      assigned_at: nil,
      assigned_by: nil,
      assignment_revision: assignment_revision.to_i + 1
    )
  end

  def as_catalog(teacher_name: nil, lesson_pricing: true)
    payload = {
      id:,
      firstName: first_name,
      lastName: last_name,
      preferredName: preferred_name,
      photo: photo_url,
      dateOfBirth: date_of_birth&.iso8601,
      gender:,
      status:,
      email: user&.email,
      phone:,
      preferredContactMethod: preferred_contact_method,
      preferredContactValue: preferred_contact_value,
      address:,
      teacherId: teacher_id,
      teacher: teacher_name || teacher_profile&.display_label,
      assignmentRevision: assignment_revision,
      assignedAt: assigned_at&.iso8601,
      assignedBy: self[:assigned_by],
      grade:,
      studentCode: student_code,
      enrollmentDate: enrollment_date&.iso8601,
      academicYear: academic_year,
      subjects: Array(subjects),
      level:,
      locationPreference: location_preference,
      preferredDays: Array(preferred_days),
      preferredTimeNotes: preferred_time_notes,
      preferredAvailabilitySlots: TeacherAvailability.student_preferred_slots(self),
      learnerType: learner_type,
      parentName: parent_name,
      relationship:,
      parentEmail: parent_email,
      parentPhone: parent_phone,
      emergencyName: emergency_name,
      emergencyRelationship: emergency_relationship,
      emergencyPhone: emergency_phone,
      notes:,
      deletedAt: deleted_at&.iso8601,
      createdAt: created_at&.iso8601
    }
    payload[:lessonPricing] = Students::LessonPricing.catalog_rows(self) if lesson_pricing
    payload.with_indifferent_access
  end

  private

  def assigner_id(assigner)
    assigner.respond_to?(:id) ? assigner.id : assigner
  end

  def user_matches_workspace
    return if user.blank? || workspace.blank? || user.workspace_id == workspace_id

    errors.add(:workspace_id, 'must match the user workspace')
  end

  def teacher_matches_workspace
    return if teacher_profile.blank? || teacher_profile.workspace_id == workspace_id

    errors.add(:teacher_id, 'must belong to the same workspace')
  end
end
