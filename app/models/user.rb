# frozen_string_literal: true

class User < ApplicationRecord
  devise :database_authenticatable,
         :registerable,
         :recoverable,
         :rememberable,
         :validatable,
         :omniauthable,
         omniauth_providers: [:google_oauth2]

  attr_accessor :skip_workspace_presence

  enum role: { owner: 0, teacher: 1, student: 2 }

  belongs_to :workspace, optional: true, inverse_of: :users
  has_one :owned_workspace, class_name: 'Workspace', foreign_key: :owner_id, inverse_of: :owner,
                            dependent: :restrict_with_error
  has_one :teacher_profile, dependent: :destroy, inverse_of: :user
  has_one :student_profile, dependent: :destroy, inverse_of: :user
  has_many :assigned_student_profiles, class_name: 'StudentProfile', foreign_key: :assigned_by,
                                       inverse_of: :assigned_by_user, dependent: :nullify
  has_many :reviewed_homework_responses, class_name: 'HomeworkResponse', foreign_key: :reviewed_by_id,
                                         inverse_of: :reviewed_by, dependent: :nullify
  has_many :created_student_transactions, class_name: 'StudentTransaction', foreign_key: :created_by_id,
                                          inverse_of: :created_by, dependent: :restrict_with_error
  has_many :confirmed_student_transactions, class_name: 'StudentTransaction', foreign_key: :confirmed_by_id,
                                            inverse_of: :confirmed_by, dependent: :restrict_with_error
  has_many :created_teacher_payouts, class_name: 'TeacherPayout', foreign_key: :created_by_id,
                                     inverse_of: :created_by, dependent: :restrict_with_error
  has_many :authored_student_notes, class_name: 'StudentNote', foreign_key: :author_id,
                                    inverse_of: :author, dependent: :restrict_with_error

  validates :full_name, presence: true, length: { minimum: 2 }
  validates :workspace, presence: true, unless: :workspace_optional?
  validate :single_profile_type

  DEVISE_SEARCH_EXCLUSIONS = %w[encrypted_password reset_password_token reset_password_sent_at
                                remember_created_at].freeze

  APPEARANCE_KEYS = %w[style color background theme chart font heading radius].freeze
  APPEARANCE_VALUE = /\A[a-z0-9-]+\z/

  def self.ransack_excluded_attributes
    DEVISE_SEARCH_EXCLUSIONS
  end

  def self.generate_password
    "Aa1#{SecureRandom.base58(12)}"
  end

  def self.sanitize_appearance(raw)
    source = raw.respond_to?(:to_h) ? raw.to_h.stringify_keys : {}
    APPEARANCE_KEYS.each_with_object({}) do |key, hash|
      value = source[key].to_s
      next if value.blank?
      next if !APPEARANCE_VALUE.match?(value)

      hash[key] = value
    end
  end

  def appearance_payload
    self.class.sanitize_appearance(appearance)
  end

  private

  def workspace_optional?
    skip_workspace_presence
  end

  def single_profile_type
    return unless teacher_profile && student_profile

    errors.add(:base, 'cannot have both a teacher profile and a student profile')
  end
end
