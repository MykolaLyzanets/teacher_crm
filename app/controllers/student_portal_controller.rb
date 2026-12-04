# frozen_string_literal: true

class StudentPortalController < ApplicationController
  prepend_before_action :authenticate_user!
  before_action :require_student!
  before_action :load_portal_context

  layout 'student_portal'
  helper LessonsHelper
  helper FinanceHelper

  def home
    load_portal_finance
    profile = current_user.student_profile
    @nearest_homework = HomeworkStudent.nearest_todo_item(profile) if profile.present?
    @recent_materials = Array(@materials_items).first(3)
  end

  def calendar; end

  def homework; end

  def materials; end

  def payments
    load_portal_finance
  end

  def profile; end

  def notifications
    @notifications = []
  end

  private

  def require_student!
    unless current_user.student?
      redirect_to dashboard_path, alert: I18n.t('app.student_portal.staff_denied')
      return
    end
    return unless current_user.student_profile&.archived?

    sign_out current_user
    redirect_to new_user_session_path, alert: I18n.t('app.students.not_found_text')
  end

  def load_portal_context
    profile = current_user.student_profile
    @portal_lessons = Lessons::StudentCatalog.for(profile)
    @next_lesson = Lessons::NextForStudent.call(profile)
    load_portal_extras
  end

  def load_portal_extras
    load_portal_homework
    profile = current_user.student_profile
    @materials_items = profile.present? ? Material.portal_items_for(profile) : []
    @materials_badge = helpers.portal_new_materials_count(@materials_items)
  end

  def load_portal_finance
    profile = current_user.student_profile
    return if profile.blank?

    @finance = StudentPortal::Finance.new(student_profile: profile).call
  end

  def load_portal_homework
    profile = current_user.student_profile
    return if profile.blank?

    @homework_records = HomeworkStudent.portal_scope(profile).to_a
    @homework_items = @homework_records.map(&:as_student_portal_item)
    @homework_summary = HomeworkStudent.portal_summary(@homework_records)
    @homework_badge = @homework_summary[:needsAttention]
  end
end
