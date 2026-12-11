# frozen_string_literal: true

module StudentsHelper
  STATUS_TONE = {
    'active' => 'olive',
    'trial' => 'amber',
    'paused' => 'neutral',
    'archived' => 'rose'
  }.freeze

  SUBJECTS = %w[English Mathematics Science IELTS Spanish Music].freeze
  WEEK_DAYS = %w[Monday Tuesday Wednesday Thursday Friday Saturday Sunday].freeze
  ACADEMIC_YEARS = %w[2024/2025 2025/2026 2026/2027].freeze
  LEVELS = [
    %w[Beginner beginner],
    %w[Elementary elementary],
    %w[Intermediate intermediate],
    %w[Upper-intermediate upper_intermediate],
    %w[Advanced advanced]
  ].freeze
  WEEKDAY_SHORT = {
    'Monday' => 'mon',
    'Tuesday' => 'tue',
    'Wednesday' => 'wed',
    'Thursday' => 'thu',
    'Friday' => 'fri',
    'Saturday' => 'sat',
    'Sunday' => 'sun'
  }.freeze
  CANCELLED_LESSON_STATUSES = %w[cancelled cancelled_charged cancelled_not_charged].freeze
  HOMEWORK_DONE_STATUSES = %w[reviewed submitted].freeze

  def student_grade_options(current)
    options = Array(I18n.t('app.students.grades'))
    current = current.to_s.strip
    return [options, nil] if current.blank?

    selected = options.find { |grade| grade == current } ||
               options.find { |grade| student_grade_key(grade) == student_grade_key(current) }
    options += [current] if selected.nil?
    [options.uniq, selected || current]
  end

  def student_grade_key(value)
    text = value.to_s.downcase
    return 'adult' if text.match?(/adult|доросл/)

    text[/\d+/]
  end

  def student_display_name(student)
    student[:preferredName].presence ||
      [student[:firstName], student[:lastName]].compact_blank.join(' ').presence ||
      t('app.common.student')
  end

  def student_initials(student)
    source = student_display_name(student)
    parts = source.split(/\s+/).compact_blank
    return 'ST' if parts.empty?
    return parts.first[0, 2].upcase if parts.size == 1

    "#{parts[0][0]}#{parts[1][0]}".upcase
  end

  def student_avatar(student, size: nil)
    classes = ['students-page__avatar']
    classes << "students-page__avatar--#{size}" if size
    content_tag(:span, class: classes.join(' ')) do
      if student[:photo].present?
        image_tag(student[:photo], alt: '', class: 'students-page__avatar-img')
      else
        student_initials(student)
      end
    end
  end

  def student_status_label(status)
    key = status.to_s
    I18n.t("app.statuses.#{key}", default: key.humanize)
  end

  def student_status_tone(status)
    STATUS_TONE[status.to_s] || 'neutral'
  end

  def percent_of_total(part, total)
    return '—' if total.to_i.zero?

    "#{(part.to_f / total * 100).round}%"
  end

  def student_monthly_change_text(percent)
    return '—' if percent.nil?
    return t('app.common.no_change') if percent.zero?

    sign = percent.positive? ? '+' : ''
    t('app.common.vs_last_month', value: "#{sign}#{percent}%")
  end

  def weekday_short_label(day)
    key = WEEKDAY_SHORT[day.to_s] || day.to_s[0, 3].downcase
    t("app.calendar.weekdays_short.#{key}", default: day.to_s[0, 3])
  end

  def student_profile_school_sections?
    user_signed_in? && current_user.workspace&.school?
  end

  def student_stats_cards(stats)
    stats = stats.with_indifferent_access
    total = stats[:totalStudents]
    cards = [
      {
        id: 'all', label: t('app.students.stats_total'), value: total,
        support: t('app.students.stats_total_support'), icon: 'users', tone: 'orange',
        aria: t('app.students.stats_total_aria')
      },
      {
        id: 'active', label: t('app.students.stats_active'), value: stats[:activeStudents],
        support: percent_of_total(stats[:activeStudents], total), icon: 'school', tone: 'orange',
        aria: t('app.students.stats_active_aria')
      }
    ]
    if student_profile_school_sections?
      cards += [
        {
          id: 'assigned', label: t('app.students.stats_assigned'), value: stats[:assignedStudents],
          support: percent_of_total(stats[:assignedStudents], total), icon: 'user-check', tone: 'pink',
          aria: t('app.students.stats_assigned_aria')
        },
        {
          id: 'unassigned', label: t('app.students.stats_unassigned'), value: stats[:unassignedStudents],
          support: percent_of_total(stats[:unassignedStudents], total), icon: 'user-x', tone: 'blue',
          aria: t('app.students.stats_unassigned_aria')
        }
      ]
    end
    cards << {
      id: 'newThisMonth', label: t('app.students.stats_new'), value: stats[:newThisMonth],
      support: student_monthly_change_text(stats[:monthlyChangePercent]), icon: 'chart-pie', tone: 'blue',
      aria: t('app.students.stats_new_aria')
    }
    cards
  end

  def student_subject_line(student)
    subjects = Array(student[:subjects]).compact_blank
    level = student_level_label(student[:level])
    return "#{level} #{subjects.first}" if level.present? && subjects.first.present?
    return subjects.first if subjects.first.present?
    return level if level.present?

    student[:grade].presence || t('app.common.student')
  end

  def student_level_label(level)
    key = level.to_s
    return if key.blank?

    underscored = key.tr(' -', '_').downcase
    t("app.students.levels.#{underscored}", default: key.tr('_', '-').sub(/\b\w/, &:upcase))
  end

  def student_location_label(value)
    key = value.to_s
    return if key.blank?

    t("app.common.#{key}", default: key.humanize)
  end

  def student_contact_method_options
    StudentProfile.preferred_contact_methods.keys.map do |key|
      [student_preferred_contact_label(key), key]
    end
  end

  def student_preferred_contact_label(method)
    t("app.students.contact_#{method}", default: method.to_s.humanize)
  end

  def student_preferred_contact_display(student)
    method = student[:preferredContactMethod].to_s.presence || 'email'
    label = student_preferred_contact_label(method)
    return label if !StudentProfile.messenger_contact?(method)

    value = student[:preferredContactValue].to_s.strip
    value.present? ? "#{label} · #{value}" : label
  end

  def student_messenger_contact?(method)
    StudentProfile.messenger_contact?(method)
  end

  def student_relationship_label(value)
    key = value.to_s
    return if key.blank?

    t("app.students.relationship_#{key}", default: key.humanize)
  end

  def student_profile_date_label(value)
    raw = value.to_s
    return if raw.blank?

    date = Date.iso8601(raw[0, 10])
    format = I18n.locale.to_s.start_with?('ua') ? '%-d %B' : '%B %-d'
    I18n.l(date, format:)
  rescue ArgumentError, TypeError
    raw[0, 10]
  end

  def student_activity_date_label(value)
    raw = value.to_s[0, 10]
    return t('app.students.today') if raw == Date.current.iso8601

    student_profile_date_label(raw)
  end

  def student_lesson_cancelled?(lesson)
    status = lesson[:status].to_s
    CANCELLED_LESSON_STATUSES.include?(status) || status.start_with?('cancelled')
  end

  def student_lesson_upcoming?(lesson, now: Time.zone.now)
    status = lesson[:status].to_s
    return false if student_lesson_cancelled?(lesson) || %w[completed no_show].include?(status)

    today = now.to_date.iso8601
    date = lesson[:date].to_s
    date > today || (date == today && lesson[:endTime].to_s >= now.strftime('%H:%M'))
  end

  def student_profile_tab_items
    tabs = [
      { id: 'overview', label: t('app.students.tab_overview') },
      { id: 'lessons', label: t('app.students.tab_lessons') },
      { id: 'homework', label: t('app.students.tab_homework') }
    ]
    tabs << { id: 'payments', label: t('app.students.tab_payments') } if can_view_finance?
    tabs << { id: 'notes', label: t('app.students.tab_notes') }
    tabs
  end

  def student_profile_tab_path(student, tab_id)
    tab_id.to_s == 'overview' ? student_path(student[:id]) : student_path(student[:id], tab: tab_id)
  end

  def student_upcoming_lessons(lessons, now: Time.zone.now)
    Array(lessons).select { |lesson| student_lesson_upcoming?(lesson, now:) }
                  .sort_by { |lesson| [lesson[:date].to_s, lesson[:startTime].to_s] }
  end

  def student_completed_lessons(lessons)
    Array(lessons).select { |lesson| lesson[:status].to_s == 'completed' }
  end

  def student_profile_stats(lessons:, homework:)
    completed = student_completed_lessons(lessons)
    upcoming = student_upcoming_lessons(lessons)
    month_key = Date.current.strftime('%Y-%m')
    homework_items = Array(homework)
    done = homework_items.count do |item|
      HOMEWORK_DONE_STATUSES.include?(student_homework_facing(item).to_s)
    end
    homework_percent = homework_items.empty? ? nil : ((done.to_f / homework_items.size) * 100).round

    {
      lessonsCompleted: completed.size,
      lessonsCompletedThisMonth: completed.count { |lesson| lesson[:date].to_s.start_with?(month_key) },
      upcomingLessons: upcoming.size,
      nextLessonDate: upcoming.first&.dig(:date),
      homeworkCompletedPercent: homework_percent,
      homeworkCompletedLabel: if homework_items.empty?
                                t('app.students.stats_homework_none')
                              else
                                t(
                                  'app.students.stats_homework_of', done:, total: homework_items.size
                                )
                              end
    }.with_indifferent_access
  end

  def student_activity_items(lessons:, homework:, notes:, finance: nil, include_finance: false)
    items = []
    review_statuses = %w[needs_review needs_revision submitted]
    Array(homework).each do |item|
      facing = student_homework_facing(item)
      next if HOMEWORK_DONE_STATUSES.exclude?(facing) && review_statuses.exclude?(facing)

      items << {
        title: t('app.students.activity_homework', title: item[:title]),
        date: (item[:submittedAt].presence || item[:dueDate] || item[:assignedDate]).to_s[0, 10]
      }
    end
    student_completed_lessons(lessons).each do |lesson|
      items << {
        title: t('app.students.activity_lesson', title: lesson[:title].presence || lesson[:subject]),
        date: lesson[:date].to_s
      }
    end
    Array(notes).each do |note|
      items << { title: note[:body].to_s.truncate(72), date: note[:createdAt].to_s[0, 10] }
    end
    if include_finance
      Array(finance&.dig(:transactions)).first(3).each do |item|
        items << {
          title: item[:description].presence || t("app.payments.types.#{item[:type]}",
                                                  default: item[:type].to_s.humanize),
          date: item[:date].to_s
        }
      end
    end
    items.select { |item| item[:date].present? }
         .sort_by { |item| item[:date].to_s }
         .last(6).reverse
  end

  def student_profile_stat_cards(stats)
    stats = stats.with_indifferent_access
    next_support = if stats[:nextLessonDate].present?
                     t('app.students.stats_next_on', date: student_profile_date_label(stats[:nextLessonDate]))
                   else
                     t('app.students.stats_no_upcoming')
                   end
    [
      {
        label: t('app.students.stats_lessons_completed'),
        value: stats[:lessonsCompleted].to_s,
        support: t('app.students.stats_lessons_month', count: stats[:lessonsCompletedThisMonth].to_i),
        icon: 'grad'
      },
      {
        label: t('app.students.stats_upcoming_lessons'),
        value: stats[:upcomingLessons].to_s,
        support: next_support,
        icon: 'calendar-event'
      },
      {
        label: t('app.students.stats_homework_completed'),
        value: stats[:homeworkCompletedPercent].nil? ? '—' : "#{stats[:homeworkCompletedPercent]}%",
        support: stats[:homeworkCompletedLabel],
        icon: 'clipboard-check'
      }
    ]
  end

  def student_lesson_status_label(status)
    key = status.to_s
    t("app.statuses.#{key}", default: key.humanize)
  end

  def student_lesson_status_tone(status)
    case status.to_s
    when 'completed' then 'olive'
    when 'pending', 'cancelled_charged' then 'amber'
    when 'cancelled', 'cancelled_not_charged', 'no_show' then 'rose'
    else 'neutral'
    end
  end

  def student_attendance_label(lesson)
    return '—' if student_lesson_cancelled?(lesson)

    attendance = lesson[:attendance].to_s
    attendance = 'attended' if attendance == 'present'
    return t('app.students.attendance_none') if attendance.blank?

    t("app.students.attendance.#{attendance}", default: attendance.humanize)
  end

  def student_format_label(student, pricing: nil)
    location = student_location_label(student[:locationPreference])
    return if location.blank?

    duration = pricing&.dig(:defaultDurationMinutes).presence || 60
    "#{location} · #{t('app.students.minutes', count: duration)}"
  end

  def student_tag_line(student)
    [
      student[:grade],
      student[:academicYear],
      *Array(student[:preferredDays]).map { |day| weekday_short_label(day).presence || day }
    ].compact_blank.join(' · ').presence
  end

  def student_balance_label(cents, currency = 'EUR')
    amount = money_label(cents.to_i.abs, currency)
    if cents.to_i.positive?
      t('app.students.balance_credit', amount:)
    elsif cents.to_i.negative?
      t('app.students.balance_due', amount:)
    else
      t('app.students.balance_zero', amount: money_label(0, currency))
    end
  end

  def student_payment_status_label(cents, currency = 'UAH', pending_count = 0)
    return t('app.payments.status_payment_pending') if pending_count.to_i.positive?

    student_profile_balance_status(cents, currency, nil)[:hint]
  end

  def student_profile_balance_status(balance_cents, currency, reference_price_cents)
    reference = reference_price_cents.to_i
    cents = balance_cents.to_i
    if cents.negative?
      {
        state: :negative,
        health: 'debt',
        hint: t('app.students.balance_owed', amount: money_label(cents.abs, currency))
      }
    elsif reference.positive? && cents < reference
      {
        state: :low,
        health: 'low_balance',
        hint: t('app.students.balance_low_hint', amount: money_label(reference, currency))
      }
    else
      hint =
        if reference.positive?
          t('app.students.balance_covers_lessons', count: cents / reference)
        else
          t('app.students.available_credit')
        end
      {
        state: :healthy,
        health: 'healthy',
        hint:
      }
    end
  end

  def student_balance_status_badge(health)
    tone = payment_status_tone(health)
    label =
      if health.to_s == 'debt'
        t('app.students.negative_balance_badge')
      else
        t("app.payments.status_#{health}", default: health.to_s.humanize)
      end
    icon = pay_health_badge_icon(health)
    tag.span(class: "pay-status-badge pay-status-badge--#{tone}") do
      safe_join([icon_tag(icon, size: 14), label])
    end
  end

  def student_ledger_date_label(value)
    raw = value.to_s[0, 10]
    return if raw.blank?

    date = Date.iso8601(raw)
    if I18n.locale.to_s.downcase.start_with?('en')
      format = I18n.t('app.students.ledger_date_format', default: '%b %-d, %Y')
      date.strftime(format)
    else
      format_lesson_day_long(raw)
    end
  rescue ArgumentError, TypeError
    raw
  end

  def student_ledger_filter_label(key)
    if key.to_s == 'all'
      t('app.students.ledger_filter_all')
    else
      t("app.students.ledger_filter_#{key}",
        default: t("app.student_portal.payments.filter_#{key}", default: key.humanize))
    end
  end

  def student_ledger_type_badge_tone(category)
    case category.to_s
    when 'top_ups' then 'olive'
    when 'refunds' then 'amber'
    else 'neutral'
    end
  end

  def student_ledger_unconfirmed?(item)
    %w[pending rejected].include?(item[:confirmationStatus].to_s)
  end

  def student_topped_up_hint(pending_count)
    if pending_count.to_i.positive?
      t('app.students.pending_awaiting_confirmation', count: pending_count.to_i)
    else
      t('app.students.confirmed_payments')
    end
  end

  def student_profile_transaction_status(item)
    key = item[:confirmationStatus].presence || item[:status].presence
    return '—' if key.blank?

    I18n.t("app.payments.tx_status_#{key}", default: key.to_s.humanize)
  end

  def student_profile_finance_paths
    {
      studentPayment: payments_student_payment_path,
      confirmPayment: payments_confirm_payment_path,
      rejectPayment: payments_reject_payment_path,
      adjustment: payments_adjustment_path,
      refund: payments_refund_path
    }
  end

  def student_ledger_filter_counts(ledger)
    rows = Array(ledger)
    counts = Finance::StudentLedgerCategories::FILTER_KEYS.index_with do |key|
      rows.count { |item| item[:category].to_s == key }
    end
    counts.merge(all: rows.size).with_indifferent_access
  end

  def student_ledger_rows(transactions)
    sorted = Array(transactions).sort_by { |item| [item[:date].to_s, item[:createdAt].to_s, item[:id].to_s] }
    running = 0
    rows = sorted.map do |item|
      counted = item[:type].to_s != 'debt_allocation' && %w[pending rejected].exclude?(item[:confirmationStatus].to_s)
      running += item[:amountCents].to_i if counted
      item.merge(balanceAfterCents: running)
    end
    rows.reverse
  end

  def student_note_visibility_label(visibility)
    case visibility.to_s
    when 'admin' then t('app.students.note_admin')
    when 'student' then t('app.students.note_student')
    else t('app.students.note_teacher')
    end
  end

  def teacher_picker_name(teacher)
    teacher[:displayName].presence || [teacher[:firstName],
                                       teacher[:lastName]].compact_blank.join(' ').presence || t('app.common.teacher')
  end

  def teacher_picker_initials(teacher)
    parts = teacher_picker_name(teacher).split(/\s+/).compact_blank
    return 'T' if parts.empty?
    return parts.first[0, 2].upcase if parts.size == 1

    "#{parts[0][0]}#{parts[1][0]}".upcase
  end

  def teacher_picker_meta(teacher)
    "#{teacher_picker_role(teacher)} · #{t('app.students.assign_load', count: teacher[:assignedCount].to_i)}"
  end

  def teacher_picker_role(teacher)
    teacher[:jobTitle].presence || Array(teacher[:subjects]).first(2).join(', ').presence || t('app.common.teacher')
  end

  def teacher_picker_role_line(teacher)
    [teacher_picker_role(teacher), student_status_label(teacher[:status])].compact_blank.join(' · ')
  end

  def teacher_picker_tone(status)
    status.to_s == 'active' ? 'olive' : 'neutral'
  end

  def assign_dialog_turbo_data
    { turbo: true, turbo_frame: 'assign_dialog' }
  end

  def unassign_dialog_turbo_data
    { turbo: true, turbo_frame: 'unassign_dialog' }
  end

  def student_assign_dialog_path(student)
    assign_dialog_students_path(student_ids: [student[:id]])
  end

  def student_delete_dialog_path(student)
    delete_dialog_students_path(student_id: student[:id])
  end

  def student_homework_facing(item)
    item[:status].presence || item[:facing].to_s
  end

  def student_homework_tone(status)
    {
      'overdue' => 'rose',
      'resubmission_requested' => 'rose',
      'needs_revision' => 'rose',
      'in_progress' => 'amber',
      'assigned' => 'amber',
      'submitted' => 'amber',
      'reviewed' => 'olive'
    }[status.to_s] || 'neutral'
  end
end
