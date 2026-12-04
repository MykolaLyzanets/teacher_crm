# frozen_string_literal: true

class DashboardController < AppController
  helper LessonsHelper

  def index
    @now = Time.zone.now
    @teacher_view = current_user.teacher? || current_workspace&.individual?
    lessons = catalog_lessons
    if @teacher_view
      homework_records = homeworks_scope.includes(:students).ordered_by_due.to_a
      homework_review = Homework.dashboard_review_items(homework_records, now: @now)
      @dashboard = Dashboard::Presenter.teacher(
        helpers.current_user_display_name,
        lessons:,
        now: @now,
        homework_review:
      )
    else
      @dashboard = admin_dashboard(lessons)
      @lessons_by_date = lessons.group_by { |lesson| lesson[:date].to_s }
    end
  end

  private

  def admin_dashboard(lessons)
    dashboard = Dashboard::Presenter.admin(
      lessons:,
      teachers: teacher_catalog_payloads,
      now: @now
    )
    return dashboard if !can_view_finance? || current_workspace.blank?

    Dashboard::FinanceData.new(
      workspace: current_workspace,
      students: student_profiles_scope,
      teachers: teacher_profiles_scope
    ).apply(dashboard)
  end
end
