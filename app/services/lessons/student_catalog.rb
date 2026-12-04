# frozen_string_literal: true

module Lessons
  class StudentCatalog
    def self.for(student_profile)
      new(student_profile).call
    end

    def initialize(student_profile)
      @student_profile = student_profile
    end

    def call
      return [] if @student_profile.blank?

      records = @student_profile.lessons.order(:starts_at).to_a
      return [] if records.empty?

      ActiveRecord::Associations::Preloader.new(
        records:,
        associations: [:teacher_profile, :subject, :lesson_type, :students]
      ).call
      records.map(&:as_catalog)
    end
  end
end