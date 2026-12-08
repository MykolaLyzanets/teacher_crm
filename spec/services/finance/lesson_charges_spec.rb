# frozen_string_literal: true

require 'rails_helper'

# Списання за уроки (lesson_charge) і за скасування (cancellation_charge).
# Інтеграція через Lessons::RecordOutcome — див. spec/services/lessons/record_outcome_spec.rb.
RSpec.describe 'Finance lesson charges' do
  def ensure_uah!
    Currency.where(default: true).where.not(code: 'UAH').update_all(default: false)
    Currency.find_or_create_by!(code: 'UAH') do |currency|
      currency.name = 'Ukrainian hryvnia'
      currency.symbol = '₴'
      currency.subunit_to_unit = 100
      currency.active = true
      currency[:default] = true
    end
  end

  def mark_completed!(lesson, charge: true, charged_cents: nil)
    cents = charged_cents.nil? ? lesson.billed_price_cents.to_i : charged_cents
    lesson.update!(
      status: :completed,
      attendance: :present,
      actual_duration_minutes: 60,
      charge_decision: charge ? :charge : :no_charge,
      charged_cents: charge ? cents : 0
    )
    lesson
  end

  def mark_cancelled!(lesson, charge: true, charged_cents: nil)
    cents = charged_cents.nil? ? lesson.billed_price_cents.to_i : charged_cents
    lesson.update!(
      status: :cancelled,
      charge_decision: charge ? :charge : :no_charge,
      charged_cents: charge ? cents : 0
    )
    lesson
  end

  let(:workspace) { create(:workspace) }
  let(:owner) { workspace.owner }
  let(:teacher) { create(:teacher_profile, workspace:) }
  let(:student) { create(:student_profile, workspace:, teacher_profile: teacher) }

  before { ensure_uah! }

  describe Finance::TakeLessonPayment do
    describe 'positive' do
      it 'debits the student and creates teacher earning for a completed charged lesson' do
        lesson = create(:lesson, teacher:, students: [student], with_student: false, price_cents: 3500)
        mark_completed!(lesson)
        lesson.teacher_profile.update!(compensation_percent: 50)

        service = described_class.new(lesson:, created_by: owner)
        expect(service.save).to be(true)
        expect(service.student_transactions.map(&:amount_cents)).to eq([-3500])
        expect(service.teacher_earnings.first.earning_cents).to eq(1750)
        expect(Finance::StudentBalance.new(student_profile: student).balance_cents).to eq(-3500)
      end

      it 'uses charge_cents constructor override when given' do
        lesson = create(:lesson, teacher:, students: [student], with_student: false, price_cents: 5000)
        mark_completed!(lesson, charged_cents: 5000)

        expect(described_class.new(lesson:, created_by: owner, charge_cents: 1200).save).to be(true)
        charge = StudentTransaction.transaction_lesson_charge.find_by!(lesson_id: lesson.id)
        expect(charge.amount_cents).to eq(-1200)
      end

      it 'falls back to billed_price when charge_decision is charge but charged_cents is zero' do
        lesson = create(:lesson, teacher:, students: [student], with_student: false, price_cents: 2800)
        mark_completed!(lesson, charged_cents: 0)

        expect(described_class.new(lesson:, created_by: owner).save).to be(true)
        expect(StudentTransaction.transaction_lesson_charge.find_by!(lesson_id: lesson.id).amount_cents).to eq(-2800)
      end

      it 'bills each student on a group lesson' do
        students = create_list(:student_profile, 2, workspace:, teacher_profile: teacher)
        subject = create(:subject, teacher_profile: teacher)
        lesson_type = create(:lesson_type, :group, subject:, price_cents: 1500)
        lesson = create(
          :lesson,
          teacher:,
          subject:,
          lesson_type:,
          students:,
          with_student: false,
          price_cents: 1500
        )
        mark_completed!(lesson)

        expect(described_class.new(lesson:, created_by: owner).save).to be(true)
        expect(StudentTransaction.transaction_lesson_charge.where(lesson_id: lesson.id).count).to eq(2)
        expect(TeacherEarning.where(lesson_id: lesson.id).count).to eq(2)
      end

      it 'bills each group student their own lesson price' do
        first, second = create_list(:student_profile, 2, workspace:, teacher_profile: teacher)
        subject = create(:subject, teacher_profile: teacher)
        lesson_type = create(:lesson_type, :group, subject:, price_cents: nil)
        StudentLessonTypePrice.create!(workspace:, student_profile: first, lesson_type:, price_cents: 20_000,
                                       currency: 'UAH')
        StudentLessonTypePrice.create!(workspace:, student_profile: second, lesson_type:, price_cents: 15_000,
                                       currency: 'UAH')
        lesson = create(
          :lesson,
          teacher:,
          subject:,
          lesson_type:,
          students: [first, second],
          with_student: false,
          price_cents: nil
        )
        mark_completed!(lesson, charged_cents: 0)
        lesson.update!(charge_decision: :charge)

        expect(described_class.new(lesson:, created_by: owner).save).to be(true)
        expect(
          StudentTransaction.transaction_lesson_charge.find_by!(lesson_id: lesson.id,
                                                                student_profile: first).amount_cents
        ).to eq(-20_000)
        expect(
          StudentTransaction.transaction_lesson_charge.find_by!(lesson_id: lesson.id,
                                                                student_profile: second).amount_cents
        ).to eq(-15_000)
      end

      it 'is idempotent when save is called twice' do
        lesson = create(:lesson, teacher:, students: [student], with_student: false, price_cents: 2000)
        mark_completed!(lesson)

        described_class.new(lesson:, created_by: owner).save
        expect(described_class.new(lesson:, created_by: owner).save).to be(true)

        expect(StudentTransaction.transaction_lesson_charge.where(lesson_id: lesson.id).count).to eq(1)
        expect(Finance::StudentBalance.new(student_profile: student).balance_cents).to eq(-2000)
      end

      it 'returns success without rows when charge_decision is no_charge' do
        lesson = create(:lesson, teacher:, students: [student], with_student: false, price_cents: 3000)
        mark_completed!(lesson, charge: false)

        service = described_class.new(lesson:, created_by: owner)
        expect(service.save).to be(true)
        expect(service.student_transactions).to be_empty
        expect(StudentTransaction.where(lesson_id: lesson.id)).to be_empty
      end

      it 'returns success without rows when billed amount is zero' do
        lesson = create(:lesson, teacher:, students: [student], with_student: false, price_cents: 0)
        mark_completed!(lesson)

        expect(described_class.new(lesson:, created_by: owner).save).to be(true)
        expect(StudentTransaction.where(lesson_id: lesson.id)).to be_empty
      end

      it 'uses teacher compensation_percent for earnings (default 60% from DB)' do
        lesson = create(:lesson, teacher:, students: [student], with_student: false, price_cents: 10_000)
        mark_completed!(lesson)
        lesson.teacher_profile.update!(compensation_percent: 25)

        described_class.new(lesson:, created_by: owner).save
        expect(TeacherEarning.find_by!(lesson_id: lesson.id).earning_cents).to eq(2500)
      end
    end

    describe 'negative' do
      it 'refuses a lesson that is not completed' do
        lesson = create(:lesson, teacher:, students: [student], with_student: false, price_cents: 1000)
        service = described_class.new(lesson:, created_by: owner)

        expect(service.save).to be(false)
        expect(service.error_messages.join).to include(I18n.t('app.lessons.finance_lesson_not_completed'))
      end

      it 'refuses when actor is missing' do
        lesson = create(:lesson, teacher:, students: [student], with_student: false, price_cents: 1000)
        mark_completed!(lesson)

        expect(described_class.new(lesson:, created_by: nil).save).to be(false)
      end

      it 'refuses when teacher profile is missing' do
        lesson = create(:lesson, teacher:, students: [student], with_student: false, price_cents: 1000)
        mark_completed!(lesson)
        allow(lesson).to receive(:teacher_profile).and_return(nil)

        expect(described_class.new(lesson:, created_by: owner).save).to be(false)
      end

      it 'fails when UAH currency cannot be resolved' do
        lesson = create(:lesson, teacher:, students: [student], with_student: false, price_cents: 1000)
        mark_completed!(lesson)
        allow(Finance::FinanceHelper).to receive(:finance_currency!).and_raise(ActiveRecord::RecordNotFound)

        service = described_class.new(lesson:, created_by: owner)
        expect(service.save).to be(false)
        expect(service.error_messages.join).to include(I18n.t('app.lessons.finance_currency_not_configured'))
      end
    end
  end

  describe Finance::TakeCancellationPayment do
    describe 'positive' do
      it 'debits the student for a charged cancellation' do
        lesson = create(:lesson, teacher:, students: [student], with_student: false, price_cents: 2200)
        mark_cancelled!(lesson)

        service = described_class.new(lesson:, created_by: owner)
        expect(service.save).to be(true)
        charge = StudentTransaction.transaction_cancellation_charge.find_by!(lesson_id: lesson.id)
        expect(charge.amount_cents).to eq(-2200)
        expect(service.teacher_earnings.first.kind).to eq('cancellation_charged')
      end

      it 'skips teacher earning when pay_teacher is false' do
        lesson = create(:lesson, teacher:, students: [student], with_student: false, price_cents: 1800)
        mark_cancelled!(lesson)

        expect(
          described_class.new(lesson:, created_by: owner, pay_teacher: false).save
        ).to be(true)
        expect(StudentTransaction.transaction_cancellation_charge.where(lesson_id: lesson.id)).to exist
        expect(TeacherEarning.where(lesson_id: lesson.id)).to be_empty
      end

      it 'does not charge when charge_decision is no_charge' do
        lesson = create(:lesson, teacher:, students: [student], with_student: false, price_cents: 2500)
        mark_cancelled!(lesson, charge: false)

        expect(described_class.new(lesson:, created_by: owner).save).to be(true)
        expect(StudentTransaction.where(lesson_id: lesson.id)).to be_empty
      end

      it 'charges only selected group students on cancellation' do
        first, second = create_list(:student_profile, 2, workspace:, teacher_profile: teacher)
        subject = create(:subject, teacher_profile: teacher)
        lesson_type = create(:lesson_type, :group, subject:, price_cents: nil)
        StudentLessonTypePrice.create!(workspace:, student_profile: first, lesson_type:, price_cents: 20_000,
                                       currency: 'UAH')
        StudentLessonTypePrice.create!(workspace:, student_profile: second, lesson_type:, price_cents: 15_000,
                                       currency: 'UAH')
        lesson = create(
          :lesson,
          teacher:,
          subject:,
          lesson_type:,
          students: [first, second],
          with_student: false,
          price_cents: nil
        )
        mark_cancelled!(lesson)
        lesson.update!(charge_decision: :charge, charged_cents: 20_000)

        expect(
          described_class.new(
            lesson:,
            created_by: owner,
            student_attendances: { first.id.to_s => 'absent', second.id.to_s => 'excused' }
          ).save
        ).to be(true)
        expect(
          StudentTransaction.transaction_cancellation_charge.find_by!(lesson_id: lesson.id,
                                                                      student_profile: first).amount_cents
        ).to eq(-20_000)
        expect(
          StudentTransaction.transaction_cancellation_charge.where(lesson_id: lesson.id, student_profile: second)
        ).to be_empty
      end

      it 'is idempotent on duplicate processing' do
        lesson = create(:lesson, teacher:, students: [student], with_student: false, price_cents: 900)
        mark_cancelled!(lesson)

        described_class.new(lesson:, created_by: owner).save
        expect(described_class.new(lesson:, created_by: owner).save).to be(true)
        expect(StudentTransaction.transaction_cancellation_charge.where(lesson_id: lesson.id).count).to eq(1)
      end
    end

    describe 'negative' do
      it 'refuses a lesson that is not cancelled' do
        lesson = create(:lesson, teacher:, students: [student], with_student: false, price_cents: 1000)
        service = described_class.new(lesson:, created_by: owner)

        expect(service.save).to be(false)
        expect(service.error_messages.join).to match(/cancelled/i)
      end

      it 'refuses when teacher profile is missing' do
        lesson = create(:lesson, teacher:, students: [student], with_student: false, price_cents: 1000)
        mark_cancelled!(lesson)
        allow(lesson).to receive(:teacher_profile).and_return(nil)

        expect(described_class.new(lesson:, created_by: owner).save).to be(false)
      end

      it 'refuses when actor is missing' do
        lesson = create(:lesson, teacher:, students: [student], with_student: false, price_cents: 1000)
        mark_cancelled!(lesson)

        service = described_class.new(lesson:, created_by: nil)
        expect(service.save).to be(false)
        expect(service.error_messages.join).to include(I18n.t('app.lessons.finance_actor_missing'))
      end
    end
  end

  describe 'student balance after payments and charges' do
    it 'reduces balance after top-up and lesson charge' do
      Finance::AddStudentPayment.new(
        workspace:,
        student_profile: student,
        created_by: owner,
        amount_cents: 10_000,
        method: :cash,
        confirm: true
      ).save

      lesson = create(:lesson, teacher:, students: [student], with_student: false, price_cents: 3500)
      mark_completed!(lesson)
      Finance::TakeLessonPayment.new(lesson:, created_by: owner).save

      expect(Finance::StudentBalance.new(student_profile: student).balance_cents).to eq(6500)
    end

    it 'can drive balance negative when there is no prior payment' do
      lesson = create(:lesson, teacher:, students: [student], with_student: false, price_cents: 4000)
      mark_completed!(lesson)
      Finance::TakeLessonPayment.new(lesson:, created_by: owner).save

      expect(Finance::StudentBalance.new(student_profile: student).balance_cents).to eq(-4000)
    end
  end

  # Документація відомих/зафіксованих проблем (регресійні тести див. вище).
  describe 'known product quirks (documented)' do
    it 'stores lesson EUR list price as UAH cents on charge without FX conversion' do
      lesson = create(:lesson, teacher:, students: [student], with_student: false, price_cents: 50, currency: 'EUR')
      mark_completed!(lesson, charged_cents: 50)

      Finance::TakeLessonPayment.new(lesson:, created_by: owner).save
      charge = StudentTransaction.transaction_lesson_charge.find_by!(lesson_id: lesson.id)

      expect(charge.currency.code).to eq('UAH')
      expect(charge.amount_cents).to eq(-50)
    end
  end
end
