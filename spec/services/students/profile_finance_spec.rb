# frozen_string_literal: true

require 'rails_helper'

RSpec.describe Students::ProfileFinance do
  let(:workspace) { create(:workspace) }
  let(:teacher) { create(:teacher_profile, workspace:) }
  let(:student) { create(:student_profile, workspace:, teacher_profile: teacher) }
  let(:subject_record) { create(:subject, workspace:, teacher_profile: teacher) }
  let(:individual_type) { create(:lesson_type, subject: subject_record, name: 'Individual', mode: :individual) }
  let(:group_type) { create(:lesson_type, :group, subject: subject_record) }
  let(:zone) { teacher.time_zone }

  def store_prices(individual_cents:, group_cents:)
    StudentLessonTypePrice.create!(
      workspace:,
      student_profile: student,
      lesson_type: individual_type,
      price_cents: individual_cents,
      currency: 'UAH'
    )
    StudentLessonTypePrice.create!(
      workspace:,
      student_profile: student,
      lesson_type: group_type,
      price_cents: group_cents,
      currency: 'UAH'
    )
  end

  def create_student_lesson(lesson_type:, starts_at:, ends_at:, price_cents:)
    create(
      :lesson,
      teacher:,
      subject: subject_record,
      lesson_type:,
      students: [student],
      with_student: false,
      starts_at:,
      ends_at:,
      price_cents:
    )
  end

  describe '#pricing' do
    it 'uses the next upcoming lesson price when individual and group prices both exist' do
      store_prices(individual_cents: 50_000, group_cents: 30_000)
      create_student_lesson(
        lesson_type: individual_type,
        starts_at: zone.now + 2.days,
        ends_at: zone.now + 2.days + 1.hour,
        price_cents: 50_000
      )

      pricing = described_class.new(student_profile: student).pricing

      expect(pricing[:defaultPriceCents]).to eq(50_000)
    end

    it 'prefers individual stored price over cheaper group when there is no upcoming lesson' do
      store_prices(individual_cents: 50_000, group_cents: 30_000)

      pricing = described_class.new(student_profile: student).pricing

      expect(pricing[:defaultPriceCents]).to eq(50_000)
    end

    it 'uses upcoming group lesson price when that is the next lesson' do
      store_prices(individual_cents: 50_000, group_cents: 30_000)
      create_student_lesson(
        lesson_type: group_type,
        starts_at: zone.now + 1.day,
        ends_at: zone.now + 1.day + 1.hour,
        price_cents: 30_000
      )

      pricing = described_class.new(student_profile: student).pricing

      expect(pricing[:defaultPriceCents]).to eq(30_000)
    end

    it 'uses an in-progress lesson price instead of a cheaper stored group price' do
      store_prices(individual_cents: 50_000, group_cents: 30_000)
      create_student_lesson(
        lesson_type: individual_type,
        starts_at: zone.now - 10.minutes,
        ends_at: zone.now + 50.minutes,
        price_cents: 50_000
      )

      pricing = described_class.new(student_profile: student).pricing

      expect(pricing[:defaultPriceCents]).to eq(50_000)
    end

    it 'falls back to group stored price when only group pricing exists' do
      StudentLessonTypePrice.create!(
        workspace:,
        student_profile: student,
        lesson_type: group_type,
        price_cents: 30_000,
        currency: 'UAH'
      )

      pricing = described_class.new(student_profile: student).pricing

      expect(pricing[:defaultPriceCents]).to eq(30_000)
    end
  end

  describe '#summary' do
    before { store_prices(individual_cents: 50_000, group_cents: 30_000) }

    it 'marks low balance against the next lesson price, not the cheaper group price' do
      create_student_lesson(
        lesson_type: individual_type,
        starts_at: zone.now + 1.day,
        ends_at: zone.now + 1.day + 1.hour,
        price_cents: 50_000
      )

      summary = described_class.new(student_profile: student).summary

      expect(summary[:balanceCents]).to eq(0)
      expect(summary[:balanceHealth]).to eq('low_balance')
    end
  end

  describe '#ledger' do
    def ensure_default_currency!
      Currency.where(default: true).where.not(code: 'UAH').update_all(default: false)
      Currency.find_or_create_by!(code: 'UAH') do |currency|
        currency.name = 'Ukrainian hryvnia'
        currency.symbol = '₴'
        currency.subunit_to_unit = 100
        currency.active = true
        currency[:default] = true
      end
    end

    it 'omits pending attendance from cancellation charge sublines' do
      ensure_default_currency!
      actor = workspace.owner
      lesson = create(
        :lesson,
        teacher:,
        subject: subject_record,
        lesson_type: individual_type,
        students: [student],
        with_student: false,
        starts_at: zone.now - 2.days,
        ends_at: zone.now - 2.days + 1.hour,
        status: :cancelled,
        attendance: :pending,
        price_cents: 20_000
      )
      StudentTransaction.create!(
        workspace:,
        student_profile: student,
        lesson:,
        created_by: actor,
        currency: Finance::FinanceHelper.default_currency!,
        transaction_type: :cancellation_charge,
        amount_cents: -20_000,
        status: :confirmed,
        confirmed_by: actor,
        confirmed_at: Time.current
      )

      I18n.with_locale(:ua) do
        entry = described_class.new(student_profile: student).ledger_entries.first

        expect(entry[:subline]).not_to include('Pending')
        expect(entry[:subline]).to include(I18n.t('app.students.ledger_by', name: actor.full_name))
      end
    end
  end
end
