# frozen_string_literal: true

class StudentsController < AppController
  helper LessonsHelper
  helper FinanceHelper
  helper HomeworkHelper
  before_action :require_workspace!,
                only: %i[new create edit update destroy assign_dialog assign status_dialog bulk_status unassign unassign_dialog
                         delete_dialog]
  before_action :require_assign_permission!, only: %i[assign_dialog assign unassign unassign_dialog]
  before_action :set_student_record, only: %i[show edit update destroy unassign unassign_dialog]

  def index
    @students = student_catalog_payloads
    @teachers = teacher_catalog_payloads
    @stats = calculate_stats(@students)
  end

  def show
    @student = @student_record&.as_catalog(lesson_pricing: false)
    @teachers = teacher_catalog_payloads
    @teacher = @student_record&.teacher_profile&.as_catalog
    @student_homework = HomeworkStudent.portal_items_for(@student_record) if @student_record
    @student_homework ||= []
    @student_notes = student_timeline_notes_for(@student_record)
    @finance = nil
    @pricing = nil
    @balance_cents = 0
    @student_lessons = Lessons::StudentCatalog.for(@student_record)
    if @student_record
      profile_finance = Students::ProfileFinance.new(student_profile: @student_record)
      @finance = profile_finance.summary
      @balance_cents = profile_finance.balance_cents
      @pricing = profile_finance.pricing
    end
    @profile_tab = student_profile_tab
    @materials_by_id = materials_library_by_id
    return if @student_record.present?

    render :show, status: :not_found
  end

  def new
    @student = default_student_attrs
    @teachers = teacher_catalog_payloads
    @editing = false
  end

  def edit
    return if @student_record.blank?

    @student = @student_record.as_catalog
    @teachers = teacher_catalog_payloads
    @editing = true
    render :new
  end

  def create
    service = Students::Create.new(workspace: current_workspace, actor: current_user, params: student_params)
    if service.save
      name = service.student_profile.display_label
      notice = if service.invited?
                 I18n.t('app.students.created_and_invited',
                        name:)
               else
                 I18n.t('app.students.created', name:)
               end
      redirect_to student_path(service.student_profile), notice:
    else
      @student = student_form_attrs
      @teachers = teacher_catalog_payloads
      @editing = false
      flash.now[:alert] = service.error_messages.to_sentence
      render :new, status: :unprocessable_entity
    end
  end

  def update
    return if @student_record.blank?
    return update_status if params[:status_only].present?

    service = Students::Update.new(student_profile: @student_record, actor: current_user, params: student_params)
    if service.save
      name = service.student_profile.display_label
      notice = service.invited? ? I18n.t('app.students.invite_sent', name:) : I18n.t('app.students.updated', name:)
      redirect_to student_path(service.student_profile), notice:
    else
      @student = student_form_attrs(record: @student_record)
      @teachers = teacher_catalog_payloads
      @editing = true
      flash.now[:alert] = service.error_messages.to_sentence
      render :new, status: :unprocessable_entity
    end
  end

  def destroy
    if @student_record.blank?
      redirect_to students_path, alert: I18n.t('app.students.not_found_text')
      return
    end

    name = @student_record.display_label
    Students::Destroy.new(student_profile: @student_record).call
    redirect_to students_path, notice: I18n.t('app.students.archived', name:)
  end

  def delete_dialog
    @student_record = student_profiles_scope.find_by(id: params[:student_id])
    if @student_record.blank?
      return redirect_to students_path unless turbo_frame_request?

      render :delete_dialog, layout: false
      return
    end

    @student = @student_record.as_catalog
    render :delete_dialog, layout: (turbo_frame_request? ? false : 'app')
  end

  def assign_dialog
    @student_ids = student_profiles_scope.where(id: Array(params[:student_ids])).ids
    if @student_ids.empty?
      return redirect_to students_path unless turbo_frame_request?

      render :assign_dialog, layout: false
      return
    end

    @teachers = teacher_catalog_payloads
    @selected_teacher_id =
      (student_profiles_scope.find_by(id: @student_ids.first)&.teacher_id if @student_ids.one?)
    render :assign_dialog, layout: (turbo_frame_request? ? false : 'app')
  end

  def status_dialog
    @student_ids = student_profiles_scope.where(id: Array(params[:student_ids])).ids
    if @student_ids.empty?
      return redirect_to students_path unless turbo_frame_request?

      render :status_dialog, layout: false
      return
    end

    statuses = student_profiles_scope.where(id: @student_ids).distinct.pluck(:status)
    @selected_status = statuses.one? ? statuses.first : nil
    render :status_dialog, layout: (turbo_frame_request? ? false : 'app')
  end

  def bulk_status
    service = Students::BulkUpdateStatus.new(
      student_scope: student_profiles_scope,
      student_ids: params[:student_ids],
      status: params[:status]
    )
    if service.save
      notice =
        if service.count == 1
          I18n.t('app.students.updated', name: service.name)
        else
          I18n.t('app.students.status_updated_many', count: service.count)
        end
      redirect_to students_path, notice:
    else
      redirect_to students_path, alert: service.error_messages.to_sentence
    end
  end

  def unassign_dialog
    if @student_record.blank?
      return redirect_to students_path unless turbo_frame_request?

      render :unassign_dialog, layout: false
      return
    end

    @student = @student_record.as_catalog
    render :unassign_dialog, layout: (turbo_frame_request? ? false : 'app')
  end

  def assign
    service = Students::Assign.new(
      student_scope: student_profiles_scope,
      teacher_scope: teacher_profiles_scope,
      actor: current_user,
      student_ids: params[:student_ids],
      teacher_id: params[:teacher_id]
    )
    if service.save
      notice =
        if service.count == 1
          I18n.t('app.students.assigned_to_toast', name: service.teacher_name)
        else
          I18n.t('app.students.assigned_many', count: service.count, name: service.teacher_name)
        end
      redirect_after_assignment(students_path, notice:)
    else
      redirect_after_assignment(students_path, alert: service.error_messages.to_sentence)
    end
  end

  def unassign
    if @student_record.blank?
      redirect_to students_path, alert: I18n.t('app.students.not_found_text')
      return
    end

    @student_record.unassign!
    redirect_after_assignment(student_path(@student_record), notice: I18n.t('app.students.removed_toast'))
  end

  private

  def student_timeline_notes_for(student)
    return [] if student.blank?

    student.student_notes.includes(:author).order(created_at: :desc).map(&:as_profile)
  end

  def update_status
    service = Students::UpdateStatus.new(student_profile: @student_record, status: params[:status])
    name = @student_record.display_label
    if service.save
      notice = service.became_archived? ? I18n.t('app.students.archived', name:) : I18n.t('app.students.updated', name:)
      redirect_to student_path(service.student_profile), notice:
    else
      redirect_to student_path(@student_record), alert: service.error_messages.to_sentence
    end
  end

  def student_params
    permitted = params.permit(
      :first_name, :last_name, :preferred_name, :date_of_birth, :gender, :status,
      :teacher_id, :email, :phone, :preferred_contact_method, :preferred_contact_value, :address, :learner_type,
      :parent_name, :relationship, :parent_email,
      :parent_phone, :grade, :student_code, :enrollment_date, :academic_year, :level,
      :preferred_availability_slots, :emergency_name, :emergency_relationship,
      :emergency_phone, :notes, :photo, :remove_photo, :invite_to_workspace, :lesson_pricing,
      subjects: []
    )
    permitted.delete(:teacher_id) unless can_assign_teacher?
    permitted
  end

  def set_student_record
    @student_record = student_profiles_scope
                      .includes(:user, student_lesson_type_prices: { lesson_type: :subject })
                      .find_by(id: params[:id])
  end

  def require_assign_permission!
    return if can_assign_teacher?

    redirect_to students_path, alert: I18n.t('app.teachers.forbidden')
  end

  def redirect_after_assignment(fallback, **flash)
    path = params[:return_to].to_s
    if path.start_with?('/') && !path.start_with?('//')
      redirect_to path, **flash
    else
      redirect_back fallback_location: fallback, **flash
    end
  end

  def default_student_attrs
    {
      firstName: '',
      lastName: '',
      preferredName: '',
      status: 'active',
      email: '',
      phone: '',
      preferredContactMethod: 'email',
      preferredContactValue: '',
      grade: '',
      subjects: [],
      level: '',
      locationPreference: 'online',
      preferredDays: [],
      preferredAvailabilitySlots: [],
      learnerType: 'adult',
      parentName: '',
      relationship: '',
      parentEmail: '',
      parentPhone: '',
      notes: '',
      teacherId: nil,
      lessonPricing: []
    }.with_indifferent_access
  end

  def student_form_attrs(submitted = student_params, record: nil)
    fallback = record&.as_catalog || default_student_attrs
    data = submitted.to_h.with_indifferent_access
    photo = data[:remove_photo].to_s == '1' ? nil : fallback[:photo]

    fallback.merge(
      firstName: data[:first_name].to_s,
      lastName: data[:last_name].to_s,
      preferredName: data[:preferred_name].to_s,
      dateOfBirth: data[:date_of_birth].presence,
      gender: data[:gender].to_s,
      status: data[:status].presence || 'active',
      email: data[:email].to_s,
      phone: data[:phone].to_s,
      preferredContactMethod: data[:preferred_contact_method].presence || fallback[:preferredContactMethod],
      preferredContactValue: data[:preferred_contact_value].to_s,
      address: data[:address].to_s,
      teacherId: data.key?(:teacher_id) ? data[:teacher_id].presence : fallback[:teacherId],
      grade: data[:grade].to_s,
      studentCode: data[:student_code].to_s,
      enrollmentDate: data[:enrollment_date].presence,
      academicYear: data[:academic_year].to_s,
      locationPreference: StudentProfile.location_preference_from_slots(
        preferred_availability_slots_for_form(data, fallback)
      ),
      preferredAvailabilitySlots: preferred_availability_slots_for_form(data, fallback),
      preferredTimeNotes: preferred_time_notes_for_form(data, fallback),
      preferredDays: preferred_days_for_form(data, fallback),
      learnerType: data[:learner_type].presence || fallback[:learnerType],
      parentName: data[:parent_name].to_s,
      relationship: data[:relationship].to_s,
      parentEmail: data[:parent_email].to_s,
      parentPhone: data[:parent_phone].to_s,
      notes: data[:notes].to_s,
      photo:,
      inviteToWorkspace: data[:invite_to_workspace].to_s == '1',
      lessonPricing: parse_lesson_pricing(data[:lesson_pricing])
    ).with_indifferent_access
  end

  def preferred_availability_slots_for_form(data, fallback)
    slots = TeacherAvailability.parse_slots(data[:preferred_availability_slots])
    slots.presence || Array(fallback[:preferredAvailabilitySlots])
  end

  def preferred_days_for_form(data, fallback)
    slots = preferred_availability_slots_for_form(data, fallback)
    days = TeacherAvailability.days_from_slots(slots)
    days.presence || Array(fallback[:preferredDays])
  end

  def preferred_time_notes_for_form(data, fallback)
    slots = preferred_availability_slots_for_form(data, fallback)
    TeacherAvailability.time_notes_from_slots(slots).presence || fallback[:preferredTimeNotes].to_s
  end

  def parse_lesson_pricing(raw)
    data = raw.is_a?(String) ? JSON.parse(raw) : raw
    return [] unless data.is_a?(Array)

    data.filter_map do |row|
      next if row.blank?

      h = row.with_indifferent_access
      lesson_type_id = h[:lessonTypeId].to_s.presence
      next if lesson_type_id.blank?

      {
        lessonTypeId: lesson_type_id,
        subjectId: h[:subjectId].to_s,
        subjectName: h[:subjectName].to_s,
        lessonTypeName: h[:lessonTypeName].to_s,
        priceCents: h[:priceCents].to_i,
        currency: h[:currency].presence || Finance::FinanceHelper::FINANCE_CURRENCY_CODE
      }
    end
  rescue JSON::ParserError
    []
  end

  def calculate_stats(students)
    now = Time.zone.now
    month_start = now.beginning_of_month
    next_month = month_start.next_month
    last_month = month_start.prev_month

    total = students.size
    active = students.count { |student| student[:status].to_s == 'active' }
    assigned = students.count { |student| student[:teacherId].present? }
    unassigned = total - assigned
    new_this_month = students.count { |student| created_in_range?(student, month_start, next_month) }
    new_last_month = students.count { |student| created_in_range?(student, last_month, month_start) }
    monthly_change =
      if new_last_month.zero?
        new_this_month.positive? ? 100.0 : nil
      else
        ((new_this_month - new_last_month).to_f / new_last_month * 100).round(1)
      end

    {
      totalStudents: total,
      activeStudents: active,
      assignedStudents: assigned,
      unassignedStudents: unassigned,
      newThisMonth: new_this_month,
      monthlyChangePercent: monthly_change
    }.with_indifferent_access
  end

  def created_in_range?(student, start_time, end_time)
    created = Time.zone.parse(student[:createdAt].to_s)
    created && created >= start_time && created < end_time
  rescue ArgumentError, TypeError
    false
  end

  def student_profile_tab
    allowed = %w[overview lessons homework notes]
    allowed.insert(4, 'payments') if can_view_finance?
    tab = params[:tab].to_s
    allowed.include?(tab) ? tab : 'overview'
  end
end
