# frozen_string_literal: true

module Students
  class CreateNote
    attr_reader :note, :error_messages

    def initialize(student_profile:, author:, content:)
      @student_profile = student_profile
      @author = author
      @content = content
    end

    def save
      @note = StudentNote.new(
        student_profile: @student_profile,
        author: @author,
        content: @content.to_s.strip
      )
      if @note.save
        @error_messages = []
        true
      else
        @error_messages = @note.errors.full_messages
        false
      end
    end
  end
end
