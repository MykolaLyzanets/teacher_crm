# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'Individual user finance', :individual_user, type: :request do
  let!(:workspace) { create_individual_workspace!(full_name: 'Finance Owner') }
  let(:owner) { workspace.owner }
  let(:teacher) { owner.teacher_profile }
  let!(:subject_record) { create(:subject, workspace:, teacher_profile: teacher, name: 'Math') }
  let!(:lesson_type) { create(:lesson_type, subject: subject_record, name: 'Individual', mode: :individual) }
  let!(:student) { create_individual_student!(workspace:, teacher:, index: 1, lesson_type:, price_cents: 50_000) }

  before do
    ensure_uah_currency!
    teacher.update!(compensation_percent: 50)
    sign_in owner
  end

  def add_payment!(amount_cents:, confirm: true)
    post payments_student_payment_path, params: {
      student_profile_id: student.id,
      amount_cents:,
      method: 'cash',
      confirm:
    }, as: :json
  end

  it 'records pending payment without changing balance' do
    add_payment!(amount_cents: 10_000, confirm: false)

    expect(response).to have_http_status(:ok)
    expect(balance_for(student)).to eq(0)
    expect(StudentTransaction.pending.transaction_payment.where(student_profile: student).count).to eq(1)
  end

  it 'confirms payment and increases balance' do
    add_payment!(amount_cents: 20_000, confirm: true)

    expect(response).to have_http_status(:ok)
    expect(balance_for(student)).to eq(20_000)
  end

  it 'charges lesson from balance and creates teacher earning' do
    add_payment!(amount_cents: 80_000, confirm: true)
    lesson = create_individual_lesson!(
      teacher:,
      subject_record:,
      lesson_type:,
      student:,
      starts_at: 2.days.ago.change(hour: 10, min: 0, sec: 0),
      price_cents: 50_000
    )

    patch outcome_lesson_path(id: lesson.id), params: {
      outcome: 'completed',
      attendance: 'present',
      actualDurationMinutes: 60
    }, as: :json

    expect(response).to have_http_status(:ok)
    expect(balance_for(student)).to eq(30_000)
    earning = TeacherEarning.find_by!(lesson_id: lesson.id, student_profile: student)
    expect(earning.earning_cents).to eq(25_000)
  end

  it 'allows negative balance when charging without funds' do
    lesson = create_individual_lesson!(
      teacher:,
      subject_record:,
      lesson_type:,
      student:,
      starts_at: 2.days.ago.change(hour: 11, min: 0, sec: 0),
      price_cents: 50_000
    )

    patch outcome_lesson_path(id: lesson.id), params: {
      outcome: 'completed',
      attendance: 'present',
      actualDurationMinutes: 60
    }, as: :json

    expect(response).to have_http_status(:ok)
    expect(balance_for(student)).to eq(-50_000)
  end

  it 'is idempotent on repeated lesson charge' do
    lesson = create_individual_lesson!(
      teacher:,
      subject_record:,
      lesson_type:,
      student:,
      starts_at: 3.days.ago.change(hour: 10, min: 0, sec: 0),
      price_cents: 50_000
    )

    2.times do
      patch outcome_lesson_path(id: lesson.id), params: {
        outcome: 'completed',
        attendance: 'present',
        actualDurationMinutes: 60
      }, as: :json
    end

    expect(StudentTransaction.transaction_lesson_charge.where(lesson_id: lesson.id).count).to eq(1)
    expect(TeacherEarning.where(lesson_id: lesson.id).count).to eq(1)
    expect(balance_for(student)).to eq(-50_000)
  end

  it 'refunds a confirmed payment up to remaining balance' do
    add_payment!(amount_cents: 15_000, confirm: true)
    payment = StudentTransaction.transaction_payment.confirmed.where(student_profile: student).last

    post payments_refund_path, params: {
      payment_id: payment.id,
      amount_cents: 5_000
    }, as: :json

    expect(response).to have_http_status(:ok)
    expect(balance_for(student)).to eq(10_000)
    expect(StudentTransaction.transaction_refund.where(related_transaction_id: payment.id).sum(:amount_cents).abs).to eq(5_000)
  end

  it 'shows ledger history on student payments tab without English Pending for cancel charge' do
    lesson = create_individual_lesson!(
      teacher:,
      subject_record:,
      lesson_type:,
      student:,
      starts_at: 1.day.from_now.change(hour: 10, min: 0, sec: 0),
      price_cents: 50_000
    )
    patch outcome_lesson_path(id: lesson.id), params: {
      outcome: 'cancelled',
      attendance: 'absent',
      chargeDecision: 'charge',
      cancellationReasonCode: 'student_late'
    }, as: :json

    get student_path(id: student.id, tab: 'payments')
    expect(response).to have_http_status(:ok)
    expect(response.body).not_to include('Pending ·')
    ledger = Students::ProfileFinance.new(student_profile: student).ledger_entries
    cancel_row = ledger.find { |row| row[:type].to_s == 'cancellation_charge' }
    expect(cancel_row[:subline]).not_to include('Pending')
  end

  it 'rejects payment for another workspace student' do
    foreign = create_individual_workspace!(full_name: 'Other Finance')
    foreign_student = create_individual_student!(
      workspace: foreign,
      teacher: foreign.owner.teacher_profile,
      index: 9
    )

    expect do
      post payments_student_payment_path, params: {
        student_profile_id: foreign_student.id,
        amount_cents: 5_000,
        method: 'cash',
        confirm: true
      }, as: :json
    end.to raise_error(ActiveRecord::RecordNotFound)

    expect(balance_for(foreign_student)).to eq(0)
  end
end
