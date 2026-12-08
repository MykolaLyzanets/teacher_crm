# frozen_string_literal: true

module Finance
  class TakeCancellationPayment
    extend ActiveModel::Naming
    extend ActiveModel::Translation

    CHARGEABLE = %w[present late absent].freeze

    # rubocop:disable Metrics/ParameterLists -- keep charge aliases + attendance map together
    def initialize(lesson:, created_by:, price_cents: nil, charge_cents: nil, pay_teacher: true,
                   create_teacher_earning: nil, student_attendances: nil)
      @lesson = lesson
      @created_by = created_by
      @price_cents = price_cents.nil? ? charge_cents : price_cents
      @pay_teacher = create_teacher_earning.nil? ? pay_teacher : create_teacher_earning
      @by_student = plain_status_map(student_attendances)
    end
    # rubocop:enable Metrics/ParameterLists

    attr_reader :lesson, :student_transactions, :teacher_earnings, :errors

    def save(use_transaction: true)
      @errors = ActiveModel::Errors.new(self)
      @student_transactions = []
      @teacher_earnings = []
      validate_lesson
      return false if errors.any?

      workspace = lesson.teacher_profile.workspace
      currency = FinanceHelper.currency_for_lesson(lesson)
      billable = lesson.students.filter_map do |student|
        amount = amount_for(student)
        next if amount <= 0

        [student, amount]
      end
      if billable.empty?
        load_existing_records
        return true
      end

      run_billing = lambda do
        lesson.lock!
        billable.each do |student, amount|
          bill_student!(workspace:, student:, currency:, amount:)
        end
      end

      if use_transaction
        ActiveRecord::Base.transaction { run_billing.call }
      else
        run_billing.call
      end
      true
    rescue ActiveRecord::RecordNotUnique
      load_existing_records
      true
    rescue ActiveRecord::RecordInvalid, Finance::WorkspaceMismatchError => e
      errors.add(:base, e.message)
      false
    end

    def error_messages
      errors.full_messages.uniq
    end

    private

    attr_reader :created_by, :price_cents, :pay_teacher, :by_student

    def validate_lesson
      errors.add(:lesson, 'must be cancelled') if !lesson.cancelled?
      errors.add(:lesson, 'has no teacher') if lesson.teacher_profile.blank?
      errors.add(:base, I18n.t('app.lessons.finance_actor_missing')) if created_by.blank?
    end

    def lesson_price
      return price_cents.to_i if !price_cents.nil?

      if lesson.charge_decision_charge?
        lesson.charged_cents.to_i.positive? ? lesson.charged_cents.to_i : lesson.billed_price_cents.to_i
      else
        0
      end
    end

    def amount_for(student)
      return 0 if !lesson.charge_decision_charge?
      return 0 if CHARGEABLE.exclude?(status_of(student))

      personal = Students::LessonPricing.price_cents_for_lesson_type(
        student_profile: student,
        lesson_type: lesson.lesson_type
      )
      return personal if !personal.nil?

      lesson_price
    end

    def status_of(student)
      if by_student.any?
        status = by_student[student.id.to_s]
        return 'excused' if status.blank?

        return status == 'attended' ? 'present' : status
      end

      'absent'
    end

    def plain_status_map(raw)
      return {} if raw.blank?

      hash = raw.respond_to?(:to_unsafe_h) ? raw.to_unsafe_h : raw.to_h
      hash.transform_keys(&:to_s).transform_values(&:to_s)
    end

    def bill_student!(workspace:, student:, currency:, amount:)
      FinanceHelper.check_workspace!(workspace, student)

      existing_tx = find_existing_charge(student)
      if existing_tx
        student_transactions << existing_tx
        existing_earning = find_existing_earning(student)
        teacher_earnings << existing_earning if existing_earning
        return
      end

      tx = StudentTransaction.create!(
        workspace:,
        student_profile: student,
        lesson:,
        currency:,
        transaction_type: :cancellation_charge,
        amount_cents: -amount,
        status: :confirmed,
        created_by:,
        confirmed_by: created_by,
        confirmed_at: Time.current
      )
      student_transactions << tx

      return if !pay_teacher

      teacher = lesson.teacher_profile
      earning_amount = FinanceHelper.teacher_earning_cents(amount, teacher)
      earning = TeacherEarning.create!(
        workspace:,
        teacher_profile: teacher,
        student_profile: student,
        lesson:,
        currency:,
        kind: :cancellation_charged,
        lesson_price_cents: amount,
        earning_cents: earning_amount,
        compensation_percent: teacher.compensation_rate
      )
      teacher_earnings << earning
    end

    def find_existing_charge(student)
      StudentTransaction.confirmed
                        .transaction_cancellation_charge
                        .find_by(lesson_id: lesson.id, student_profile_id: student.id)
    end

    def find_existing_earning(student)
      TeacherEarning.earning_cancellation_charged
                    .where(lesson_id: lesson.id, student_profile_id: student.id, reversed_at: nil)
                    .first
    end

    def load_existing_records
      @student_transactions = StudentTransaction.confirmed
                                                .transaction_cancellation_charge
                                                .where(lesson_id: lesson.id)
                                                .to_a
      @teacher_earnings = TeacherEarning.earning_cancellation_charged
                                        .where(lesson_id: lesson.id, reversed_at: nil)
                                        .to_a
    end
  end
end
