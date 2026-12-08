# frozen_string_literal: true

class StudentNotesController < AppController
  before_action :set_student_profile

  def create
    service = Students::CreateNote.new(
      student_profile: @student_profile,
      author: current_user,
      content: note_params[:content]
    )
    if service.save
      redirect_to student_path(@student_profile, tab: 'notes'),
                  notice: I18n.t('app.students.note_added')
    else
      redirect_to student_path(@student_profile, tab: 'notes'),
                  alert: service.error_messages.to_sentence
    end
  end

  private

  def set_student_profile
    @student_profile = student_profiles_scope.find_by(id: params[:student_id])
    return if @student_profile.present?

    redirect_to students_path, alert: I18n.t('app.students.not_found_text') and return
  end

  def note_params
    params.permit(:content)
  end
end
