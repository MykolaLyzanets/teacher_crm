# frozen_string_literal: true

class StudentNote < ApplicationRecord
  include Ransackable

  self.table_name = 'student_notes'

  MAX_CONTENT_LENGTH = 2000

  belongs_to :student_profile, foreign_key: :student_id, inverse_of: :student_notes
  belongs_to :author, class_name: 'User', inverse_of: :authored_student_notes

  validates :content, presence: true,
                      length: { maximum: MAX_CONTENT_LENGTH, message: lambda { |_object, _data|
                        I18n.t('app.students.timeline_note_too_long')
                      } }
  validate :author_shares_student_workspace

  def as_profile
    {
      id:,
      body: content,
      author: author&.full_name,
      createdAt: created_at&.iso8601
    }.with_indifferent_access
  end

  private

  def author_shares_student_workspace
    return if author.blank? || student_profile.blank?
    return if author.workspace_id == student_profile.workspace_id

    errors.add(:author_id, 'must belong to the student workspace')
  end
end
