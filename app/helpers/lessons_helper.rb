# frozen_string_literal: true

module LessonsHelper
  MONTH_SHORT_KEYS = %w[jan feb mar apr may jun jul aug sep oct nov dec].freeze

  def lesson_icon(name, size: 20, **options)
    icon_tag(name, size:, **options)
  end

  CANCEL_REASON_KEYS = %w[
    student_advance
    student_late
    student_no_show
    teacher_cancelled
    technical
    emergency
    other
  ].freeze

  CANCEL_CHARGE_DEFAULTS = {
    'student_advance' => 'no_charge',
    'student_late' => 'charge',
    'student_no_show' => 'charge',
    'teacher_cancelled' => 'no_charge',
    'technical' => 'no_charge',
    'emergency' => 'no_charge',
    'other' => 'no_charge'
  }.freeze

  def lesson_review_status(lesson)
    case lesson[:status].to_s
    when 'cancelled' then 'cancelled'
    when 'completed', 'no_show' then 'completed'
    else
      if lesson_ended?(lesson)
        'outcome_required'
      elsif lesson_started?(lesson)
        'in_progress'
      else
        'upcoming'
      end
    end
  end

  def lesson_upcoming?(lesson)
    %w[confirmed pending].include?(lesson[:status].to_s) && !lesson_started?(lesson)
  end

  def lesson_started?(lesson)
    start_at = lesson_clock_time(lesson, :startsAt, :startTime)
    start_at.present? && start_at <= Time.current
  end

  def lesson_ended?(lesson)
    finish = lesson_clock_time(lesson, :endsAt, :endTime)
    finish.present? && finish <= Time.current
  end

  def lesson_cancel_reason_keys
    CANCEL_REASON_KEYS
  end

  def lesson_cancel_charge_default(code)
    CANCEL_CHARGE_DEFAULTS[code.to_s] || 'no_charge'
  end

  def lesson_needs_outcome?(lesson)
    %w[outcome_required in_progress].include?(lesson_review_status(lesson))
  end

  def lesson_party_label(lesson)
    return t('app.lessons.group_fallback') if lesson[:type].to_s == 'group'

    lesson[:student].presence || t('app.common.student')
  end

  def lesson_teacher_link(lesson)
    name = lesson[:teacher].presence || t('app.common.teacher')
    id = lesson[:teacherId]
    lesson_entity_link(name, id.present? ? teacher_path(id) : nil)
  end

  def lesson_students_links(lesson)
    students = Array(lesson[:students])
    return lesson_party_label(lesson) if students.blank?

    links = students.map do |student|
      name = student[:name].presence || t('app.common.student')
      path = student[:id].present? ? student_path(student[:id]) : nil
      lesson_entity_link(name, path)
    end
    return links.first if links.one?

    content_tag(:span, safe_join(links), class: 'lessons-page__students')
  end

  def lesson_entity_link(name, path)
    return name if path.blank?

    link_to name, path, class: 'lessons-page__entity-link'
  end

  def lesson_subject_label(lesson)
    lesson[:subject].presence || lesson[:title].presence || t('app.lessons.default_subject')
  end

  def lesson_type_label(lesson)
    lesson[:lessonTypeName].presence || t("app.lessons.types.#{lesson[:type]}", default: lesson[:type].to_s.humanize)
  end

  def lesson_badge_tone(status)
    {
      'completed' => 'olive',
      'cancelled' => 'rose',
      'upcoming' => 'amber',
      'in_progress' => 'amber',
      'outcome_required' => 'amber'
    }[status] || 'neutral'
  end

  def lesson_cancel_reason(lesson)
    return unless lesson_review_status(lesson) == 'cancelled'

    code = lesson[:cancellationReasonCode].to_s
    return lesson[:cancellationOtherText].to_s.strip.presence || lesson[:notes].to_s.strip.presence if code == 'other'
    return t("app.lessons.cancel_reasons.#{code}") if CANCEL_REASON_KEYS.include?(code)

    lesson[:notes].to_s.strip.presence
  end

  def lesson_status_badge(lesson, review: nil)
    review ||= lesson_review_status(lesson)
    reason = lesson_cancel_reason(lesson)
    options = {
      class: "status-badge status-badge--#{lesson_badge_tone(review)}",
      data: {
        badge: '',
        action: 'mouseenter->lessons#showCancelTip mouseleave->lessons#hideCancelTip'
      }
    }
    if reason
      options[:data][:cancel_reason] = reason
      options[:'aria-label'] = "#{t("app.lessons.tab_#{review}")}: #{reason}"
    end

    content_tag(:span, t("app.lessons.tab_#{review}"), options)
  end

  def lesson_search_haystack(lesson)
    [lesson[:title], lesson[:subject], lesson[:teacher], lesson[:student]].compact_blank.join(' ').downcase
  end

  def format_lesson_day_short(date_key)
    return if date_key.blank?

    date = Date.iso8601(date_key.to_s)
    "#{date.day} #{t("app.student_portal.calendar.months_short.#{MONTH_SHORT_KEYS[date.month - 1]}")}"
  rescue ArgumentError, TypeError
    date_key.to_s.presence
  end

  def format_lesson_day_long(date_key)
    "#{format_lesson_day_short(date_key)} #{Date.iso8601(date_key.to_s).year}"
  end

  def format_lesson_agenda_date(date_key)
    date = Date.iso8601(date_key.to_s)
    weekday = t("app.calendar.weekdays.#{%w[sunday monday tuesday wednesday thursday friday saturday][date.wday]}")
    month = t("app.calendar.months_genitive.#{Date::MONTHNAMES[date.month].downcase}")
    "#{weekday}, #{date.day} #{month}"
  end

  def lesson_initials(name)
    parts = name.to_s.split(/\s+/).compact_blank
    return 'U' if parts.empty?
    return parts.first[0, 2].upcase if parts.size == 1

    "#{parts[0][0]}#{parts[1][0]}".upcase
  end

  def lesson_duration_minutes(lesson)
    start_minutes = time_to_minutes(lesson[:startTime])
    end_minutes = time_to_minutes(lesson[:endTime])
    [end_minutes - start_minutes, 0].max
  end

  def time_to_minutes(value)
    hour, minute = value.to_s.split(':').map(&:to_i)
    ((hour || 0) * 60) + (minute || 0)
  end

  def format_lesson_time_label(value)
    hour, minute = value.to_s.split(':').map(&:to_i)
    format('%<hour>02d:%<minute>02d', hour: hour.to_i, minute: minute.to_i)
  end

  def format_lesson_time_range(start_time, end_time)
    "#{format_lesson_time_label(start_time)}–#{format_lesson_time_label(end_time)}"
  end

  def lesson_price_label(lesson)
    cents = lesson[:priceCents]
    return '—' if cents.nil?

    money_label(cents, Finance::FinanceHelper::FINANCE_CURRENCY_CODE)
  end

  def lesson_homework_status(lesson)
    homework = lesson_homework_record(lesson)
    if homework.blank?
      return {
        assigned: false,
        id: nil,
        title: nil,
        dueDate: nil,
        teacher: nil,
        status: nil
      }
    end

    row = homework.as_teacher_row
    {
      assigned: true,
      id: homework.id.to_s,
      title: homework.title,
      dueDate: homework.due_at.to_date.iso8601,
      teacher: homework.teacher.display_label,
      status: row[:status],
      submissionSummary: row[:submissionSummary]
    }
  end

  def lesson_homework_record(lesson)
    lesson_id = lesson.is_a?(Lesson) ? lesson.id : lesson[:id]
    return if lesson_id.blank?

    Homework.includes(:teacher, homework_students: %i[student homework_response]).find_by(lesson_id:)
  end

  def lesson_materials_list(lesson)
    lesson_id = lesson.is_a?(Hash) ? lesson[:id] : lesson.id
    return Material.none if lesson_id.blank?

    Material.role_assignment.where(lesson_id:).order(created_at: :desc)
  end

  def lesson_attachable_materials(_lesson)
    materials_scope.library.library_standalone.order(:title)
  end

  def lesson_row_payload(lesson)
    review = lesson_review_status(lesson)
    teacher_id = lesson[:teacherId]
    lesson_currency = lesson[:currency]
    students = Array(lesson[:students]).map do |student|
      lesson_student_payload(student, teacher_id, lesson_currency, lesson_type_id: lesson[:lessonTypeId])
    end
    students = students.sort_by { |student| [student[:name].to_s.downcase, student[:id].to_i] }

    homework = lesson_homework_status(lesson)
    {
      id: lesson[:id],
      subject: lesson_subject_label(lesson),
      type: lesson[:type],
      typeLabel: lesson_type_label(lesson),
      lessonTypeName: lesson[:lessonTypeName],
      date: lesson[:date],
      dateLong: format_lesson_agenda_date(lesson[:date]),
      startTime: lesson[:startTime],
      endTime: lesson[:endTime],
      timeRange: format_lesson_time_range(lesson[:startTime], lesson[:endTime]),
      durationMinutes: lesson[:durationMinutes].presence || lesson_duration_minutes(lesson),
      startsAt: lesson[:startsAt],
      endsAt: lesson[:endsAt],
      seriesId: lesson[:seriesId],
      teacher: lesson[:teacher],
      teacherId: teacher_id,
      teacherInitials: lesson[:teacherInitials].presence || lesson_initials(lesson[:teacher]),
      teacherPhoto: lesson[:teacherPhoto],
      teacherRole: lesson[:teacherRole].presence || t('app.common.teacher'),
      teacherUrl: teacher_id.present? ? teacher_path(teacher_id) : nil,
      students:,
      party: lesson_party_label(lesson),
      price: lesson_price_label(lesson),
      priceCents: lesson[:priceCents],
      currency: lesson[:currency],
      review:,
      reviewLabel: t("app.lessons.tab_#{review}"),
      cancelReason: lesson_cancel_reason(lesson),
      cancellationReasonCode: lesson[:cancellationReasonCode],
      cancelledBy: lesson[:cancelledBy],
      chargeDecision: lesson[:chargeDecision],
      chargedCents: lesson[:chargedCents],
      homeworkAssigned: homework[:assigned],
      homeworkTitle: homework[:title],
      homeworkDueDate: homework[:dueDate],
      homeworkTeacher: homework[:teacher],
      createdAt: lesson[:createdAt],
      upcoming: lesson_upcoming?(lesson),
      location: lesson[:location],
      meetingLink: lesson[:meetingLink],
      locationText: lesson[:locationText],
      notes: lesson[:notes],
      teacherNote: lesson[:teacherNote],
      studentProgressNote: lesson[:studentProgressNote],
      attendance: lesson[:attendance],
      actualDurationMinutes: lesson[:actualDurationMinutes],
      compensationPercent: lesson[:compensationPercent],
      status: lesson[:status],
      timezone: lesson[:timezone].to_s.tr('_', ' ')
    }
  end

  def lesson_student_payload(student, teacher_id, lesson_currency = nil, lesson_type_id: nil)
    record = student.respond_to?(:[]) ? student : {}
    id = record[:id]
    name = record[:name].presence || t('app.common.student')
    assigned = teacher_id.present? && record[:teacherId].present? && record[:teacherId].to_s == teacher_id.to_s
    {
      id:,
      name:,
      initials: record[:initials].presence || lesson_initials(name),
      photo: record[:photo],
      grade: record[:grade].presence || t('app.common.student'),
      assigned:,
      url: id.present? ? student_path(id) : nil,
      balanceCents: lesson_student_balance_cents(id, lesson_currency),
      priceCents: lesson_student_price_cents(id, lesson_type_id)
    }
  end

  def lesson_student_price_cents(student_id, lesson_type_id)
    return if !can_view_finance?
    return if student_id.blank? || lesson_type_id.blank?

    @lesson_student_price_cents ||= {}
    key = "#{student_id}:#{lesson_type_id}"
    return @lesson_student_price_cents[key] if @lesson_student_price_cents.key?(key)

    profile = StudentProfile.kept.find_by(id: student_id)
    type = LessonType.find_by(id: lesson_type_id)
    @lesson_student_price_cents[key] = Students::LessonPricing.price_cents_for_lesson_type(
      student_profile: profile,
      lesson_type: type
    )
  end

  def lesson_student_balance_cents(student_id, _lesson_currency = nil)
    return if !can_view_finance?
    return if student_id.blank?

    workspace_id = current_user&.workspace_id
    return if workspace_id.blank?

    profile = StudentProfile.find_by(id: student_id, workspace_id:)
    return if profile.nil?

    Finance::StudentBalance.new(student_profile: profile).balance_cents
  end

  def lesson_details_turbo
    { turbo: true, turbo_frame: 'lesson_details' }
  end

  def lesson_dialog_turbo
    { turbo: true, turbo_frame: 'lesson_dialog' }
  end

  def lesson_edit_dialog_path(lesson)
    new_calendar_path(compact_lesson_dialog_params(lesson).merge(lesson_id: lesson[:id]))
  end

  def lesson_duplicate_dialog_path(lesson)
    new_calendar_path(compact_lesson_dialog_params(lesson))
  end

  def lesson_drawer_title(lesson)
    lesson[:lessonTypeName].presence || lesson_subject_label(lesson)
  end

  def lesson_drawer_subtitle(lesson)
    students = Array(lesson[:students])
    group = lesson[:type].to_s == 'group' || students.size > 1
    type_line = if group
                  "#{t('app.lessons.group_lesson')} · #{t('app.lessons.group_participants', count: students.size)}"
                else
                  t('app.lessons.individual_lesson')
                end
    subject = lesson_subject_label(lesson)
    subject.present? ? "#{type_line} · #{subject}" : type_line
  end

  def lesson_drawer_badge(lesson)
    status = lesson[:status].to_s
    charged = lesson[:chargedCents].to_i.positive? || lesson[:chargeDecision].to_s == 'charge'
    case status
    when 'completed'
      [t('app.lessons.status_completed'), 'olive']
    when 'cancelled'
      label = charged ? t('app.lessons.status_cancelled_charged') : t('app.lessons.status_cancelled_not_charged')
      [label, 'rose']
    when 'pending'
      [t('app.lessons.status_pending'), 'amber']
    else
      [t('app.lessons.status_confirmed'), 'olive']
    end
  end

  def lesson_note_cards(lesson)
    cards = []
    push_lesson_note(cards, t('app.lessons.note_teacher'), lesson[:teacherNote], lesson)
    push_lesson_note(cards, t('app.lessons.note_student'), lesson[:studentProgressNote], lesson)
    general = lesson[:notes].to_s.strip
    reason = lesson_cancel_reason(lesson).to_s.strip
    push_lesson_note(cards, t('app.lessons.note_teacher'), general, lesson) if general.present? && general != reason
    cards
  end

  def lesson_activity_items(lesson)
    actor = lesson[:teacher].presence || t('app.common.teacher')
    created = parse_lesson_time(lesson[:createdAt]) || parse_lesson_time("#{lesson[:date]}T#{lesson[:startTime]}")
    status = lesson[:status].to_s
    items = []
    items << { label: t('app.lessons.activity_created'), user: actor, at: created } if created
    if status == 'completed' || lesson_review_status(lesson) == 'completed'
      items << { label: t('app.lessons.activity_completed'), user: actor,
                 at: parse_lesson_time(lesson[:endsAt]) || created }
    end
    if status == 'cancelled' || lesson_review_status(lesson) == 'cancelled'
      items << { label: t('app.lessons.activity_cancelled'), user: actor,
                 at: parse_lesson_time(lesson[:endsAt]) || created }
    end
    items.reverse
  end

  def format_lesson_activity_time(value)
    time = value.is_a?(Time) ? value : parse_lesson_time(value)
    return value.to_s if time.blank?

    l(time.in_time_zone(Time.zone), format: :short)
  end

  def format_lesson_balance(cents, _currency = nil)
    amount = lesson_price_label(priceCents: cents.to_i.abs)
    if cents.to_i.positive?
      t('app.lessons.balance_credit', amount:)
    elsif cents.to_i.negative?
      t('app.lessons.balance_due', amount:)
    else
      amount
    end
  end

  def lesson_payment_summary(lesson)
    completed = lesson[:status].to_s == 'completed' || lesson_review_status(lesson) == 'completed'
    students = Array(lesson[:students])
    rows = students.map { |student| lesson_student_payment_row(lesson, student, completed:) }
    return { group: true, students: rows } if rows.size > 1

    row = rows.first
    charged = lesson[:chargedCents].to_i.positive? || row&.dig(:charged)
    {
      group: false,
      price: row&.dig(:price) || (lesson[:priceCents].to_i.zero? ? t('app.lessons.free') : lesson_price_label(lesson)),
      charge: lesson_payment_charge_label(charged:, completed:, date: lesson[:date]),
      status: lesson_payment_status_label(charged:, completed:),
      balance: row&.dig(:balance)
    }
  end

  def lesson_student_payment_row(lesson, student, completed:)
    charged_cents = lesson_student_charged_cents(lesson[:id], student[:id])
    charged = charged_cents.positive?
    price_cents = if charged
                    charged_cents
                  else
                    student[:priceCents].presence || lesson[:priceCents]
                  end
    price_cents = price_cents.to_i
    balance = student[:balanceCents]
    {
      name: student[:name].presence || t('app.common.student'),
      charged:,
      price: price_cents.zero? ? t('app.lessons.free') : lesson_price_label(priceCents: price_cents),
      charge: lesson_payment_charge_label(charged:, completed:, date: lesson[:date]),
      status: lesson_payment_status_label(charged:, completed:),
      balance: balance.nil? ? nil : format_lesson_balance(balance, lesson[:currency])
    }
  end

  def lesson_payment_charge_label(charged:, completed:, date:)
    if charged
      t('app.lessons.charge_created', date: format_lesson_day_short(date))
    elsif completed
      t('app.lessons.no_charge')
    else
      t('app.lessons.created_on_completion')
    end
  end

  def lesson_payment_status_label(charged:, completed:)
    if charged
      t('app.lessons.paid_from_balance')
    elsif completed
      t('app.lessons.no_charge_applied')
    else
      t('app.lessons.pending_completion')
    end
  end

  def lesson_student_charged_cents(lesson_id, student_id)
    return 0 if lesson_id.blank? || student_id.blank?
    return 0 if !can_view_finance?

    @lesson_student_charged_cents ||= {}
    key = lesson_id.to_s
    if !@lesson_student_charged_cents.key?(key)
      @lesson_student_charged_cents[key] = StudentTransaction.confirmed
                                                             .transaction_lesson_charge
                                                             .where(lesson_id:)
                                                             .pluck(:student_profile_id, :amount_cents)
                                                             .to_h { |id, cents| [id.to_s, cents.to_i.abs] }
    end

    @lesson_student_charged_cents[key][student_id.to_s].to_i
  end

  def lesson_editable?(lesson)
    return false if !can_manage_lessons?

    review = lesson_review_status(lesson)
    review != 'cancelled' && review != 'completed'
  end

  def lesson_manageable?
    can_manage_lessons?
  end

  private

  def compact_lesson_dialog_params(lesson)
    {
      date: lesson[:date],
      start: lesson[:startTime],
      end: lesson[:endTime],
      teacher_id: lesson[:teacherId],
      student_id: Array(lesson[:students]).dig(0, :id) || lesson[:studentId]
    }.compact
  end

  def push_lesson_note(cards, title, body, lesson)
    text = body.to_s.strip
    return if text.blank?

    author = lesson[:teacher].to_s
    date = format_lesson_day_short(lesson[:date])
    cards << { title:, body: text, meta: [author, date].compact_blank.join(' · ') }
  end

  def parse_lesson_time(value)
    return if value.blank?

    Time.iso8601(value.to_s)
  rescue ArgumentError, TypeError
    begin
      Time.zone.parse(value.to_s)
    rescue ArgumentError, TypeError
      nil
    end
  end

  def lesson_clock_time(lesson, iso_key, clock_key)
    instant = parse_lesson_time(lesson[iso_key])
    return instant if instant.present?
    return if lesson[:date].blank? || lesson[clock_key].blank?

    # Per-lesson timezone temporarily disabled — always use app zone (Europe/Kyiv).
    # zone_name = lesson[:timezone].to_s.tr(' ', '_')
    # zone = Time.find_zone(zone_name).presence || Time.zone
    Time.zone.parse("#{lesson[:date]} #{lesson[clock_key]}")
  rescue ArgumentError, TypeError
    nil
  end
end
