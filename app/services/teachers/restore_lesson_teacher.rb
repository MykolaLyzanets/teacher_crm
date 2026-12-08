# frozen_string_literal: true

module Teachers
  class RestoreLessonTeacher
    def initialize(lesson:)
      @lesson = lesson
    end

    def call
      return { ok: false, message: I18n.t('app.teachers.absence_restore_none') } if lesson.original_teacher_id.blank?

      if !lesson.substitution_substitute_assigned?
        return { ok: false, message: I18n.t('app.teachers.absence_restore_invalid') }
      end

      lesson.substitute_assignment = true
      lesson.assign_attributes(
        teacher_id: lesson.original_teacher_id,
        original_teacher_id: nil,
        substitution_status: nil
      )

      return { ok: true, lesson: } if lesson.save

      { ok: false, message: lesson.errors.full_messages.to_sentence }
    end

    private

    attr_reader :lesson
  end
end
