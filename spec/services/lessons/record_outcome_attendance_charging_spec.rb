# frozen_string_literal: true

require 'rails_helper'

# Матриця завершення уроку: відвідуваність → списання.
# Billable: present / late / absent. Не billable: excused.
RSpec.describe 'Lessons::RecordOutcome attendance and charging' do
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

  def complete!(lesson, attendance: nil, student_attendances: nil, duration: 60, via_parameters: false)
    payload = {
      outcome: 'completed',
      actualDurationMinutes: duration
    }
    payload[:attendance] = attendance if attendance.present?
    payload[:studentAttendances] = student_attendances if student_attendances.present?

    params = if via_parameters
               ActionController::Parameters.new(payload).permit(
                 :outcome, :attendance, :actualDurationMinutes,
                 studentAttendances: {}
               )
             else
               payload
             end

    service = Lessons::RecordOutcome.new(lesson:, params:)
    expect(service.save).to be(true), -> { service.error_messages.join(', ') }
    lesson.reload
    service
  end

  def charge_for(lesson, student)
    StudentTransaction.transaction_lesson_charge.find_by(lesson_id: lesson.id, student_profile: student)
  end

  def charged_student_ids(lesson)
    StudentTransaction.transaction_lesson_charge.where(lesson_id: lesson.id).pluck(:student_profile_id)
  end

  def balance(student)
    Finance::StudentBalance.new(student_profile: student).balance_cents
  end

  before { ensure_uah! }

  describe 'individual lesson completion' do
    individual_price = 25_000

    let(:teacher) { create(:teacher_profile) }
    let(:student) { create(:student_profile, workspace: teacher.workspace, teacher_profile: teacher) }

    def individual_lesson(price_cents:)
      create(:lesson, teacher:, students: [student], with_student: false, price_cents:)
    end

    {
      'present' => { charge: true, overall: 'present' },
      'attended' => { charge: true, overall: 'present' },
      'late' => { charge: true, overall: 'late' },
      'absent' => { charge: true, overall: 'absent' },
      'excused' => { charge: false, overall: 'excused' }
    }.each do |attendance, expectation|
      it "attendance=#{attendance} → overall=#{expectation[:overall]}, charge=#{expectation[:charge]}" do
        lesson = individual_lesson(price_cents: individual_price)
        complete!(lesson, attendance:)

        expect(lesson).to be_completed
        expect(lesson.attendance).to eq(expectation[:overall])

        if expectation[:charge]
          expect(lesson).to be_charge_decision_charge
          expect(lesson.charged_cents).to eq(individual_price)
          expect(charge_for(lesson, student).amount_cents).to eq(-individual_price)
          expect(balance(student)).to eq(-individual_price)
          expect(TeacherEarning.where(lesson_id: lesson.id, student_profile: student)).to exist
        else
          expect(lesson).to be_charge_decision_no_charge
          expect(lesson.charged_cents).to eq(0)
          expect(charge_for(lesson, student)).to be_nil
          expect(balance(student)).to eq(0)
          expect(TeacherEarning.where(lesson_id: lesson.id)).to be_empty
        end
      end
    end

    it 'does not charge again when completing an already completed lesson' do
      lesson = individual_lesson(price_cents: individual_price)
      complete!(lesson, attendance: 'present')
      expect(complete!(lesson, attendance: 'present')).to be_a(Lessons::RecordOutcome)
      expect(StudentTransaction.transaction_lesson_charge.where(lesson_id: lesson.id).count).to eq(1)
      expect(balance(student)).to eq(-individual_price)
    end
  end

  describe 'group lesson completion with per-student attendance' do
    let(:teacher) { create(:teacher_profile) }
    let(:subject_record) { create(:subject, teacher_profile: teacher) }
    let(:lesson_type) { create(:lesson_type, :group, subject: subject_record, price_cents: nil) }
    let(:alice) do
      create(:student_profile, workspace: teacher.workspace, teacher_profile: teacher, first_name: 'Alice')
    end
    let(:bob) { create(:student_profile, workspace: teacher.workspace, teacher_profile: teacher, first_name: 'Bob') }
    let(:alice_price) { 30_000 }
    let(:bob_price) { 30_000 }

    def set_prices!(alice_cents: alice_price, bob_cents: bob_price)
      StudentLessonTypePrice.create!(workspace: teacher.workspace, student_profile: alice, lesson_type:,
                                     price_cents: alice_cents, currency: 'UAH')
      StudentLessonTypePrice.create!(workspace: teacher.workspace, student_profile: bob, lesson_type:,
                                     price_cents: bob_cents, currency: 'UAH')
    end

    def group_lesson
      lesson = build(:lesson, teacher:, subject: subject_record, lesson_type:, with_student: false, price_cents: nil)
      lesson.students = [alice, bob]
      lesson.save!
      lesson
    end

    def attendances(alice_status, bob_status)
      { alice.id.to_s => alice_status, bob.id.to_s => bob_status }
    end

    # status pairs → who is charged + expected overall attendance on the lesson
    {
      %w[present present] => { charged: %i[alice bob], overall: 'present', total: 60_000 },
      %w[attended attended] => { charged: %i[alice bob], overall: 'present', total: 60_000 },
      %w[late late] => { charged: %i[alice bob], overall: 'late', total: 60_000 },
      %w[absent absent] => { charged: %i[alice bob], overall: 'absent', total: 60_000 },
      %w[excused excused] => { charged: [], overall: 'excused', total: 0 },

      %w[present excused] => { charged: %i[alice], overall: 'present', total: 30_000 },
      %w[attended excused] => { charged: %i[alice], overall: 'present', total: 30_000 },
      %w[excused present] => { charged: %i[bob], overall: 'present', total: 30_000 },
      %w[excused attended] => { charged: %i[bob], overall: 'present', total: 30_000 },

      %w[late excused] => { charged: %i[alice], overall: 'late', total: 30_000 },
      %w[excused late] => { charged: %i[bob], overall: 'late', total: 30_000 },
      %w[absent excused] => { charged: %i[alice], overall: 'absent', total: 30_000 },
      %w[excused absent] => { charged: %i[bob], overall: 'absent', total: 30_000 },

      %w[present late] => { charged: %i[alice bob], overall: 'late', total: 60_000 },
      %w[late present] => { charged: %i[alice bob], overall: 'late', total: 60_000 },
      %w[present absent] => { charged: %i[alice bob], overall: 'absent', total: 60_000 },
      %w[absent present] => { charged: %i[alice bob], overall: 'absent', total: 60_000 },
      %w[late absent] => { charged: %i[alice bob], overall: 'absent', total: 60_000 },
      %w[absent late] => { charged: %i[alice bob], overall: 'absent', total: 60_000 },
      %w[attended late] => { charged: %i[alice bob], overall: 'late', total: 60_000 },
      %w[attended absent] => { charged: %i[alice bob], overall: 'absent', total: 60_000 },
      %w[late attended] => { charged: %i[alice bob], overall: 'late', total: 60_000 },
      %w[absent attended] => { charged: %i[alice bob], overall: 'absent', total: 60_000 }
    }.each do |(alice_status, bob_status), expectation|
      it "Alice=#{alice_status}, Bob=#{bob_status} → overall=#{expectation[:overall]}" do
        set_prices!
        lesson = group_lesson
        complete!(lesson, attendance: 'attended', student_attendances: attendances(alice_status, bob_status))

        expect(lesson).to be_completed
        expect(lesson.attendance).to eq(expectation[:overall])
        expect(lesson.charged_cents).to eq(expectation[:total])
        if expectation[:total].positive?
          expect(lesson).to be_charge_decision_charge
        else
          expect(lesson).to be_charge_decision_no_charge
        end

        expected_ids = expectation[:charged].map { |key| public_send(key).id }
        expect(charged_student_ids(lesson)).to match_array(expected_ids)

        if expectation[:charged].include?(:alice)
          expect(charge_for(lesson, alice).amount_cents).to eq(-alice_price)
          expect(balance(alice)).to eq(-alice_price)
        else
          expect(charge_for(lesson, alice)).to be_nil
          expect(balance(alice)).to eq(0)
        end

        if expectation[:charged].include?(:bob)
          expect(charge_for(lesson, bob).amount_cents).to eq(-bob_price)
          expect(balance(bob)).to eq(-bob_price)
        else
          expect(charge_for(lesson, bob)).to be_nil
          expect(balance(bob)).to eq(0)
        end

        expect(TeacherEarning.where(lesson_id: lesson.id).count).to eq(expectation[:charged].size)
      end
    end

    it 'uses different personal prices when only one student is billable' do
      set_prices!(alice_cents: 20_000, bob_cents: 15_000)
      lesson = group_lesson
      complete!(
        lesson,
        attendance: 'attended',
        student_attendances: attendances('excused', 'present')
      )

      expect(lesson.charged_cents).to eq(15_000)
      expect(charge_for(lesson, alice)).to be_nil
      expect(charge_for(lesson, bob).amount_cents).to eq(-15_000)
      expect(balance(alice)).to eq(0)
      expect(balance(bob)).to eq(-15_000)
    end

    it 'charges each billable student their own price when both attend' do
      set_prices!(alice_cents: 20_000, bob_cents: 15_000)
      lesson = group_lesson
      complete!(
        lesson,
        attendance: 'present',
        student_attendances: attendances('present', 'late')
      )

      expect(lesson.charged_cents).to eq(35_000)
      expect(charge_for(lesson, alice).amount_cents).to eq(-20_000)
      expect(charge_for(lesson, bob).amount_cents).to eq(-15_000)
      expect(balance(alice)).to eq(-20_000)
      expect(balance(bob)).to eq(-15_000)
    end

    it 'falls back to overall attendance for every student when studentAttendances is missing' do
      set_prices!
      lesson = group_lesson
      complete!(lesson, attendance: 'excused')

      expect(lesson.attendance).to eq('excused')
      expect(lesson.charged_cents).to eq(0)
      expect(charged_student_ids(lesson)).to be_empty
      expect(balance(alice)).to eq(0)
      expect(balance(bob)).to eq(0)
    end

    it 'charges both when studentAttendances is missing and overall is present' do
      set_prices!
      lesson = group_lesson
      complete!(lesson, attendance: 'present')

      expect(charged_student_ids(lesson)).to contain_exactly(alice.id, bob.id)
      expect(lesson.charged_cents).to eq(60_000)
    end

    context 'with three students' do
      let(:cara) do
        create(:student_profile, workspace: teacher.workspace, teacher_profile: teacher, first_name: 'Cara')
      end

      before do
        set_prices!(alice_cents: 10_000, bob_cents: 20_000)
        StudentLessonTypePrice.create!(
          workspace: teacher.workspace,
          student_profile: cara,
          lesson_type:,
          price_cents: 30_000,
          currency: 'UAH'
        )
      end

      it 'charges only billable subset among three students' do
        lesson = build(:lesson, teacher:, subject: subject_record, lesson_type:, with_student: false, price_cents: nil)
        lesson.students = [alice, bob, cara]
        lesson.save!

        complete!(
          lesson,
          attendance: 'attended',
          student_attendances: {
            alice.id.to_s => 'excused',
            bob.id.to_s => 'absent',
            cara.id.to_s => 'present'
          }
        )

        expect(lesson.charged_cents).to eq(50_000)
        expect(charge_for(lesson, alice)).to be_nil
        expect(charge_for(lesson, bob).amount_cents).to eq(-20_000)
        expect(charge_for(lesson, cara).amount_cents).to eq(-30_000)
        expect(balance(alice)).to eq(0)
        expect(balance(bob)).to eq(-20_000)
        expect(balance(cara)).to eq(-30_000)
      end

      it 'charges nobody when all three are excused' do
        lesson = build(:lesson, teacher:, subject: subject_record, lesson_type:, with_student: false, price_cents: nil)
        lesson.students = [alice, bob, cara]
        lesson.save!

        complete!(
          lesson,
          attendance: 'excused',
          student_attendances: {
            alice.id.to_s => 'excused',
            bob.id.to_s => 'excused',
            cara.id.to_s => 'excused'
          }
        )

        expect(lesson).to be_charge_decision_no_charge
        expect(lesson.charged_cents).to eq(0)
        expect(StudentTransaction.where(lesson_id: lesson.id)).to be_empty
      end
    end
  end

  describe 'JSON / ActionController::Parameters path (browser payload)' do
    let(:teacher) { create(:teacher_profile) }
    let(:subject_record) { create(:subject, teacher_profile: teacher) }
    let(:lesson_type) { create(:lesson_type, :group, subject: subject_record, price_cents: nil) }
    let(:first) { create(:student_profile, workspace: teacher.workspace, teacher_profile: teacher) }
    let(:second) { create(:student_profile, workspace: teacher.workspace, teacher_profile: teacher) }

    before do
      [first, second].each do |profile|
        StudentLessonTypePrice.create!(
          workspace: teacher.workspace,
          student_profile: profile,
          lesson_type:,
          price_cents: 30_000,
          currency: 'UAH'
        )
      end
    end

    def build_group
      lesson = build(:lesson, teacher:, subject: subject_record, lesson_type:, with_student: false, price_cents: nil)
      lesson.students = [first, second]
      lesson.save!
      lesson
    end

    {
      %w[attended excused] => { charged: :first, skipped: :second },
      %w[excused attended] => { charged: :second, skipped: :first },
      %w[late excused] => { charged: :first, skipped: :second },
      %w[absent excused] => { charged: :first, skipped: :second },
      %w[excused excused] => { charged: nil, skipped: %i[first second] },
      %w[present present] => { charged: %i[first second], skipped: [] }
    }.each do |(left, right), expectation|
      it "via Parameters: #{left}/#{right} charges correctly" do
        lesson = build_group
        complete!(
          lesson,
          attendance: 'attended',
          student_attendances: { first.id.to_s => left, second.id.to_s => right },
          via_parameters: true
        )

        charged_keys = Array(expectation[:charged]).compact
        skipped_keys = Array(expectation[:skipped])

        charged_keys.each do |key|
          student = public_send(key)
          expect(charge_for(lesson, student).amount_cents).to eq(-30_000)
        end
        skipped_keys.each do |key|
          expect(charge_for(lesson, public_send(key))).to be_nil
        end
        expect(charged_student_ids(lesson).size).to eq(charged_keys.size)
      end
    end

    it 'reproduces the reported bug scenario: excused + present charges only present' do
      lesson = build_group
      complete!(
        lesson,
        attendance: 'attended',
        student_attendances: {
          first.id.to_s => 'excused',
          second.id.to_s => 'attended'
        },
        via_parameters: true
      )

      expect(lesson.charged_cents).to eq(30_000)
      expect(charge_for(lesson, first)).to be_nil
      expect(charge_for(lesson, second).amount_cents).to eq(-30_000)
      expect(balance(first)).to eq(0)
      expect(balance(second)).to eq(-30_000)
    end
  end

  describe 'group cancellation charging by selected students' do
    let(:teacher) { create(:teacher_profile) }
    let(:subject_record) { create(:subject, teacher_profile: teacher) }
    let(:lesson_type) { create(:lesson_type, :group, subject: subject_record, price_cents: nil) }
    let(:first) { create(:student_profile, workspace: teacher.workspace, teacher_profile: teacher) }
    let(:second) { create(:student_profile, workspace: teacher.workspace, teacher_profile: teacher) }

    before do
      StudentLessonTypePrice.create!(workspace: teacher.workspace, student_profile: first, lesson_type:,
                                     price_cents: 20_000, currency: 'UAH')
      StudentLessonTypePrice.create!(workspace: teacher.workspace, student_profile: second, lesson_type:,
                                     price_cents: 15_000, currency: 'UAH')
    end

    def cancel!(lesson, charge_decision:, student_attendances: nil, via_parameters: false)
      payload = {
        outcome: 'cancelled',
        reason_code: 'student_no_show',
        charge_decision:
      }
      payload[:studentAttendances] = student_attendances if student_attendances

      params = if via_parameters
                 ActionController::Parameters.new(payload).permit(
                   :outcome, :reason_code, :charge_decision,
                   studentAttendances: {}
                 )
               else
                 payload
               end

      service = Lessons::RecordOutcome.new(lesson:, params:)
      expect(service.save).to be(true), -> { service.error_messages.join(', ') }
      lesson.reload
    end

    def cancellation_charge(lesson, student)
      StudentTransaction.transaction_cancellation_charge.find_by(lesson_id: lesson.id, student_profile: student)
    end

    def group_lesson
      lesson = build(:lesson, teacher:, subject: subject_record, lesson_type:, with_student: false, price_cents: nil)
      lesson.students = [first, second]
      lesson.save!
      lesson
    end

    {
      %w[absent excused] => { first: 20_000, second: nil, total: 20_000 },
      %w[excused absent] => { first: nil, second: 15_000, total: 15_000 },
      %w[absent absent] => { first: 20_000, second: 15_000, total: 35_000 },
      %w[excused excused] => { first: nil, second: nil, total: 0 },
      %w[present excused] => { first: 20_000, second: nil, total: 20_000 },
      %w[late excused] => { first: 20_000, second: nil, total: 20_000 }
    }.each do |(left, right), expectation|
      it "cancel charge with #{left}/#{right}" do
        lesson = group_lesson
        cancel!(
          lesson,
          charge_decision: 'charge',
          student_attendances: { first.id.to_s => left, second.id.to_s => right },
          via_parameters: true
        )

        expect(lesson.charged_cents).to eq(expectation[:total])
        if expectation[:first]
          expect(cancellation_charge(lesson, first).amount_cents).to eq(-expectation[:first])
        else
          expect(cancellation_charge(lesson, first)).to be_nil
        end
        if expectation[:second]
          expect(cancellation_charge(lesson, second).amount_cents).to eq(-expectation[:second])
        else
          expect(cancellation_charge(lesson, second)).to be_nil
        end
      end
    end

    it 'charges nobody when charge_decision is no_charge even if attendances are billable' do
      lesson = group_lesson
      cancel!(
        lesson,
        charge_decision: 'no_charge',
        student_attendances: { first.id.to_s => 'absent', second.id.to_s => 'absent' },
        via_parameters: true
      )

      expect(lesson).to be_charge_decision_no_charge
      expect(lesson.charged_cents).to eq(0)
      expect(StudentTransaction.where(lesson_id: lesson.id)).to be_empty
    end
  end
end
