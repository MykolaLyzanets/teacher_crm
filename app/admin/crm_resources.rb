# frozen_string_literal: true

CRM_ADMIN_RESOURCES = {
  Currency => {
    priority: 20,
    permit: %i[code name symbol subunit_to_unit active default],
    index: %i[code name symbol active default],
    filters: %i[code name active default created_at],
    enum_filters: {
      active: { true => 'Так', false => 'Ні' },
      default: { true => 'Так', false => 'Ні' }
    }
  },
  StudentProfile => {
    priority: 30,
    includes: %i[user workspace teacher_profile],
    permit: %i[
      user_id workspace_id teacher_id assigned_by first_name last_name preferred_name
      date_of_birth gender status phone address parent_name parent_email parent_phone
      grade student_code enrollment_date notes deleted_at
    ],
    index: %i[first_name last_name status workspace teacher_profile user created_at],
    filters: %i[first_name last_name status workspace teacher_profile user created_at],
    enum_filters: { status: StudentProfile.statuses }
  },
  TeacherProfile => {
    priority: 31,
    includes: %i[user workspace],
    permit: %i[
      user_id workspace_id first_name last_name display_name job_title status phone timezone
      bio senior_teacher compensation_percent default_lesson_duration_minutes notes
    ],
    index: %i[first_name last_name status workspace user senior_teacher created_at],
    filters: %i[first_name last_name status workspace user senior_teacher created_at],
    enum_filters: {
      status: TeacherProfile.statuses,
      senior_teacher: { true => 'Так', false => 'Ні' }
    }
  },
  Subject => {
    priority: 40,
    includes: %i[workspace teacher_profile],
    permit: %i[workspace_id teacher_id name is_active],
    index: %i[name is_active workspace teacher_profile],
    filters: %i[name is_active workspace teacher_profile created_at],
    enum_filters: { is_active: { true => 'Так', false => 'Ні' } }
  },
  LessonType => {
    priority: 41,
    includes: [:subject],
    permit: %i[subject_id name kind mode default_duration_minutes is_active price_cents currency],
    index: %i[name kind mode subject is_active default_duration_minutes],
    filters: %i[name kind mode subject is_active created_at],
    enum_filters: {
      kind: LessonType.kinds,
      mode: LessonType.modes,
      is_active: { true => 'Так', false => 'Ні' }
    }
  },
  Lesson => {
    priority: 42,
    includes: %i[teacher_profile subject lesson_type],
    permit: %i[
      teacher_id subject_id lesson_type_id starts_at ends_at status location meeting_link
      location_text notes price_cents currency attendance cancellation_reason_code charge_decision
    ],
    index: %i[starts_at ends_at status teacher_profile subject lesson_type],
    filters: %i[status teacher_profile subject lesson_type starts_at created_at],
    enum_filters: {
      status: Lesson.statuses,
      location: Lesson.locations
    }
  },
  TeacherAbsence => {
    priority: 43,
    includes: [:teacher_profile],
    permit: %i[teacher_id absence_type starts_on ends_on note reason_detail],
    index: %i[teacher_profile absence_type starts_on ends_on],
    filters: %i[teacher_profile absence_type starts_on ends_on created_at],
    enum_filters: { absence_type: TeacherAbsence.absence_types }
  },
  StudentLessonTypePrice => {
    priority: 44,
    includes: %i[workspace student_profile lesson_type],
    permit: %i[workspace_id student_id lesson_type_id price_cents currency],
    index: %i[student_profile lesson_type price_cents currency workspace],
    filters: %i[workspace student_profile lesson_type created_at]
  },
  Homework => {
    priority: 50,
    includes: %i[workspace teacher lesson],
    permit: %i[
      workspace_id teacher_id lesson_id title subject topic instructions assigned_at due_at
      allow_late_submission private_note
    ],
    index: %i[title workspace teacher due_at assigned_at],
    filters: %i[title workspace teacher lesson due_at created_at]
  },
  HomeworkStudent => {
    priority: 51,
    includes: %i[homework student],
    readonly: true,
    index: %i[homework student created_at],
    filters: %i[homework student created_at]
  },
  HomeworkResponse => {
    priority: 52,
    includes: %i[homework_student reviewed_by],
    permit: %i[homework_student_id status written_response feedback score submitted_at reviewed_at reviewed_by_id],
    index: %i[homework_student status score submitted_at reviewed_at],
    filters: %i[status homework_student reviewed_by submitted_at created_at],
    enum_filters: { status: HomeworkResponse.statuses }
  },
  Material => {
    priority: 53,
    includes: %i[workspace teacher lesson homework],
    permit: %i[
      workspace_id teacher_id lesson_id homework_id title description subject status kind
      external_url attachment_role homework_response_id
    ],
    index: %i[title status kind workspace teacher created_at],
    filters: %i[title status kind workspace teacher created_at],
    enum_filters: {
      status: Material.statuses,
      kind: Material.kinds,
      attachment_role: Material.attachment_roles
    }
  },
  MaterialStudent => {
    priority: 54,
    includes: %i[material student],
    readonly: true,
    index: %i[material student created_at],
    filters: %i[material student created_at]
  },
  StudentTransaction => {
    priority: 60,
    includes: %i[workspace student_profile lesson currency created_by confirmed_by],
    permit: %i[
      workspace_id student_profile_id lesson_id currency_id transaction_type amount_cents status
      method reference internal_note confirmed_at confirmed_by_id
    ],
    index: %i[transaction_type amount_cents status student_profile workspace created_at],
    filters: %i[transaction_type status workspace student_profile lesson created_at],
    enum_filters: {
      transaction_type: StudentTransaction.transaction_types,
      status: StudentTransaction.statuses,
      method: StudentTransaction::PAYMENT_METHODS
    }
  },
  TeacherEarning => {
    priority: 61,
    includes: %i[workspace teacher_profile student_profile lesson currency],
    permit: %i[
      workspace_id teacher_profile_id student_profile_id lesson_id currency_id kind
      lesson_price_cents earning_cents compensation_percent reversed_at
    ],
    index: %i[kind earning_cents teacher_profile student_profile lesson reversed_at],
    filters: %i[kind workspace teacher_profile student_profile lesson created_at],
    enum_filters: { kind: TeacherEarning.kinds }
  },
  TeacherPayout => {
    priority: 62,
    includes: %i[workspace teacher_profile currency created_by],
    permit: %i[workspace_id teacher_profile_id currency_id amount_cents method paid_at reference note],
    index: %i[amount_cents method paid_at teacher_profile workspace],
    filters: %i[workspace teacher_profile currency paid_at created_at],
    enum_filters: { method: TeacherPayout::PAYMENT_METHODS }
  },
  TeacherPayoutAllocation => {
    priority: 63,
    includes: %i[teacher_payout teacher_earning],
    readonly: true,
    index: %i[teacher_payout teacher_earning amount_cents created_at],
    filters: %i[teacher_payout teacher_earning created_at]
  }
}.freeze

CRM_ADMIN_RESOURCES.each do |model, config|
  ActiveAdmin.register model do
    menu priority: config[:priority]

    if config[:includes].present?
      includes(*config[:includes])
    end

    config[:filters].each do |name|
      collection = config.dig(:enum_filters, name)
      if collection.present?
        filter name, as: :select, collection: collection
      else
        filter name
      end
    end

    index do
      selectable_column
      id_column
      config[:index].each do |name|
        column name do |record|
          AdminDisplayValue.for(record, name)
        end
      end
      actions
    end

    show do
      attributes_table do
        resource.class.column_names.each do |name|
          row name.to_sym do |record|
            AdminDisplayValue.for(record, name)
          end
        end
      end
    end

    if config[:readonly]
      actions :index, :show
    else
      permit_params(*config[:permit])

      form do |f|
        f.inputs do
          config[:permit].each { |name| AdminFormInput.apply(f, model, name) }
        end
        f.actions
      end
    end
  end
end