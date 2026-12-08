# frozen_string_literal: true

class LessonsController < AppController
  helper HomeworkHelper

  wrap_parameters false
  before_action :ensure_api_workspace!, only: %i[create update destroy outcome]
  before_action :require_lesson_manager!, only: %i[create update destroy]

  def index
    @lessons = lesson_catalog_records(lessons_scope.order(starts_at: :desc)).map(&:as_catalog)
    @teacher_names = @lessons.map { |lesson| lesson[:teacher].to_s }.compact_blank.uniq.sort
    @lock_teacher = current_user.teacher? || teacher_profiles_scope.where.not(status: :archived).count <= 1
    @materials_by_id = materials_library_by_id
    homework_records = homeworks_scope.ordered_by_due.to_a
    @eligible_lessons = eligible_lessons_without_homework(homework_records)
  end

  def show
    @standalone_lesson = !turbo_frame_request?
    @materials_by_id = materials_library_by_id if @standalone_lesson
    render_lesson_dialog(:show, 'lesson_details')
  end

  def cancel_dialog
    @cancel_reason = params[:reason].presence_in(LessonsHelper::CANCEL_REASON_KEYS) || 'student_advance'
    @charge_decision = helpers.lesson_cancel_charge_default(@cancel_reason)
    render_lesson_dialog(:cancel_dialog)
  end

  def delete_dialog
    render_lesson_dialog(:delete_dialog)
  end

  def outcome_dialog
    render_lesson_dialog(:outcome_dialog, require_outcome: true)
  end

  def complete_dialog
    render_lesson_dialog(:complete_dialog, require_outcome: true)
  end

  def create
    teacher = find_lesson_teacher
    return if performed?

    persist_lesson(teacher)
  end

  def update
    lesson = lessons_scope.find_by(id: params[:id])
    if lesson.blank?
      render json: { error: 'Not found' }, status: :not_found
      return
    end

    teacher = find_lesson_teacher(default: lesson.teacher_profile)
    return if performed?

    persist_lesson(teacher, lesson:)
  end

  def destroy
    lesson = find_recorded_lesson
    return if performed?

    lesson.students.clear
    lesson.destroy!
    respond_to do |format|
      format.json { head :no_content }
      format.html { redirect_back fallback_location: lessons_path, notice: I18n.t('app.lessons.deleted_toast') }
    end
  end

  def outcome
    lesson = find_recorded_lesson
    return if performed?

    service = Lessons::RecordOutcome.new(
      lesson:,
      params: outcome_params.merge(cancelled_by_id: current_user.id)
    )
    if service.save
      respond_to do |format|
        format.json { render json: service.lesson.as_catalog }
        format.html { redirect_back fallback_location: lessons_path, notice: outcome_notice(service) }
      end
    else
      messages = service.error_messages
      Rails.logger.warn("[LessonsController#outcome] lesson=#{lesson.id} errors=#{messages.inspect}")
      respond_to do |format|
        format.json { render json: { errors: messages }, status: :unprocessable_entity }
        format.html { redirect_back fallback_location: lessons_path, alert: messages.to_sentence }
      end
    end
  end

  private

  def require_lesson_manager!
    return if can_manage_lessons?

    respond_to do |format|
      format.json { render json: { error: I18n.t('app.lessons.manage_forbidden') }, status: :forbidden }
      format.html { redirect_to lessons_path, alert: I18n.t('app.lessons.manage_forbidden') }
    end
  end

  def render_lesson_dialog(view, frame = 'lesson_dialog', require_outcome: false)
    @dialog_frame = frame
    if params[:dismiss].present?
      @lesson = nil
      return render view, layout: dialog_layout
    end

    record = find_dialog_lesson
    unless record
      @lesson = nil
      return redirect_to lessons_path, alert: I18n.t('app.lessons.not_found') unless turbo_frame_request?

      return render view, layout: false
    end

    @lesson_record = record
    @lesson = helpers.lesson_row_payload(record.as_catalog)
    if require_outcome && !helpers.lesson_needs_outcome?(@lesson)
      return redirect_to lesson_path(record.id), alert: I18n.t('app.lessons.outcome_not_ready')
    end

    render view, layout: dialog_layout
  end

  def dialog_layout
    turbo_frame_request? ? false : 'app'
  end

  def find_dialog_lesson
    lesson = lessons_scope.find_by(id: params[:id])
    return if lesson.blank?
    return if current_user.teacher? && current_user.teacher_profile&.id != lesson.teacher_id

    lesson
  end

  def find_recorded_lesson
    lesson = find_dialog_lesson
    if lesson.blank?
      render json: { error: 'Not found' }, status: :not_found
      return
    end

    lesson
  end

  def outcome_notice(service)
    if service.lesson.cancelled?
      I18n.t('app.lessons.cancelled_toast')
    elsif service.lesson.completed?
      I18n.t('app.lessons.completed_toast')
    else
      I18n.t('app.lessons.corrected_toast')
    end
  end

  def persist_lesson(teacher, lesson: nil)
    if series_request? && lesson.blank?
      persist_series(teacher)
    else
      persist_single(teacher, lesson:)
    end
  end

  def persist_single(teacher, lesson: nil)
    attrs = lesson_params
    if override_requested?
      return unless authorize_override!

      attrs[:allow_overlap] = true
      attrs[:override_reason] = override_reason
    end

    service = Lessons::Create.new(teacher_profile: teacher, params: attrs, lesson:)
    if service.save
      status = lesson.present? ? :ok : :created
      render json: service.lesson.as_catalog, status:
    else
      render json: { errors: service.error_messages }, status: :unprocessable_entity
    end
  end

  def persist_series(teacher)
    skip = skip_conflicts_requested?
    override = override_requested? && !skip
    return if override && !authorize_override!

    service = Lessons::Schedule.new(
      teacher_profile: teacher,
      params: lesson_params.merge(schedule_params),
      skip_conflicts: skip,
      override:
    )
    if service.save
      render json: {
        lessons: service.lessons.map(&:as_catalog),
        skippedDates: service.skipped_dates
      }, status: :created
    else
      render json: { errors: service.error_messages }, status: :unprocessable_entity
    end
  end

  def authorize_override!
    unless can_override_schedule?
      render json: { errors: [override_forbidden_message] }, status: :forbidden
      return false
    end
    if override_reason.blank?
      render json: { errors: [override_reason_blank_message] }, status: :unprocessable_entity
      return false
    end

    true
  end

  def find_lesson_teacher(default: nil)
    id = params[:teacher_id].presence || params[:teacherId].presence || default&.id
    if id.blank?
      render json: { errors: ['Teacher is required'] }, status: :unprocessable_entity
      return
    end

    teacher = teacher_profiles_scope.find_by(id:)
    if teacher.blank? || forbidden_teacher?(teacher)
      render json: { error: 'Not found' }, status: :not_found
      return
    end

    teacher
  end

  def forbidden_teacher?(teacher)
    current_user.teacher? && current_user.teacher_profile&.id != teacher.id
  end

  def lesson_params
    permitted = lesson_permitted_params
    core_lesson_params(permitted).merge(optional_lesson_params(permitted))
  end

  def core_lesson_params(permitted)
    {
      subject_id: first_value(permitted, :subject_id, :subjectId),
      lesson_type_id: first_value(permitted, :lesson_type_id, :lessonTypeId),
      student_ids: Array(permitted[:student_ids].presence || permitted[:studentIds]),
      date: permitted[:date],
      start_time: first_value(permitted, :start_time, :startTime),
      end_time: first_value(permitted, :end_time, :endTime),
      starts_at: first_value(permitted, :starts_at, :startsAt),
      ends_at: first_value(permitted, :ends_at, :endsAt)
    }
  end

  def optional_lesson_params(permitted)
    {}.tap do |hash|
      hash[:location] = permitted[:location] if permitted.key?(:location)
      hash[:status] = permitted[:status] if permitted.key?(:status)
      assign_optional(hash, permitted, :meeting_link, :meetingLink)
      assign_optional(hash, permitted, :location_text, :locationText)
      hash[:notes] = permitted[:notes] if permitted.key?(:notes)
      assign_price(hash, permitted)
    end
  end

  def schedule_params
    permitted = lesson_permitted_params
    {
      repeat: first_value(permitted, :repeat),
      repeat_end: first_value(permitted, :repeat_end, :repeatEnd),
      weekdays: Array(permitted[:weekdays]),
      override_reason:
    }
  end

  def series_request?
    repeat = first_value(lesson_permitted_params, :repeat)
    repeat.present? && repeat != 'none'
  end

  def skip_conflicts_requested?
    boolean_flag(:skip_conflicts, :skipConflicts)
  end

  def override_requested?
    boolean_flag(:override_conflict, :overrideConflict)
  end

  def override_reason
    first_value(lesson_permitted_params, :override_reason, :overrideReason).to_s.strip.presence
  end

  def boolean_flag(*keys)
    permitted = lesson_permitted_params
    raw = keys.lazy.map { |key| permitted[key] }.find { |value| !value.nil? }
    ActiveModel::Type::Boolean.new.cast(raw)
  end

  def override_forbidden_message
    I18n.t('activemodel.errors.models.lessons/schedule.attributes.base.override_forbidden')
  end

  def override_reason_blank_message
    I18n.t('activemodel.errors.models.lessons/schedule.attributes.override_reason.blank')
  end

  def assign_price(hash, permitted)
    if permitted.key?(:price_cents)
      hash[:price_cents] = permitted[:price_cents]
    elsif permitted.key?(:priceCents)
      hash[:price_cents] = permitted[:priceCents]
    end
  end

  def lesson_permitted_params
    params.permit(
      :teacher_id, :teacherId,
      :subject_id, :subjectId,
      :lesson_type_id, :lessonTypeId,
      :date, :start_time, :startTime, :end_time, :endTime, :timezone,
      :starts_at, :startsAt, :ends_at, :endsAt,
      :location, :meeting_link, :meetingLink, :location_text, :locationText,
      :notes, :price_cents, :priceCents, :currency, :status,
      :repeat, :repeat_end, :repeatEnd,
      :skip_conflicts, :skipConflicts,
      :override_conflict, :overrideConflict,
      :override_reason, :overrideReason,
      student_ids: [], studentIds: [], weekdays: []
    )
  end

  def outcome_params
    permitted = params.permit(
      :outcome, :attendance,
      :actual_duration_minutes, :actualDurationMinutes,
      :teacher_note, :teacherNote,
      :student_progress_note, :studentProgressNote,
      :notes,
      :reason_code, :reasonCode,
      :other_reason_text, :otherReasonText,
      :cancellation_note, :cancellationNote,
      :charge_decision, :chargeDecision,
      student_attendances: {},
      studentAttendances: {}
    )
    {
      outcome: permitted[:outcome],
      attendance: permitted[:attendance],
      actual_duration_minutes: first_value(permitted, :actual_duration_minutes, :actualDurationMinutes),
      teacher_note: first_value(permitted, :teacher_note, :teacherNote),
      student_progress_note: first_value(permitted, :student_progress_note, :studentProgressNote),
      notes: permitted[:notes],
      reason_code: first_value(permitted, :reason_code, :reasonCode),
      other_reason_text: first_value(permitted, :other_reason_text, :otherReasonText),
      cancellation_note: first_value(permitted, :cancellation_note, :cancellationNote),
      charge_decision: first_value(permitted, :charge_decision, :chargeDecision),
      student_attendances: plain_status_map(
        permitted[:student_attendances].presence || permitted[:studentAttendances]
      )
    }
  end

  def plain_status_map(raw)
    return {} if raw.blank?

    (raw.respond_to?(:to_unsafe_h) ? raw.to_unsafe_h : raw.to_h).to_h
  end

  def first_value(permitted, *keys)
    keys.lazy.map { |key| permitted[key] }.find(&:present?)
  end

  def assign_optional(hash, permitted, snake, camel)
    return unless permitted.key?(snake) || permitted.key?(camel)

    hash[snake] = permitted[snake] || permitted[camel]
  end

  def eligible_lessons_without_homework(records)
    assigned_ids = records.filter_map(&:lesson_id).to_set(&:to_s)
    eligible = @lessons.select do |lesson|
      HomeworkController::ELIGIBLE_LESSON_STATUSES.include?(lesson[:status].to_s) &&
        assigned_ids.exclude?(lesson[:id].to_s)
    end
    eligible.sort_by { |lesson| [lesson[:date].to_s, lesson[:startTime].to_s] }.reverse
  end
end
