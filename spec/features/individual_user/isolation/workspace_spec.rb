# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'Individual user workspace isolation (feature)', :individual_feature, type: :feature, js: true do
  let!(:owner) do
    register_individual_via_ui!(email: "iso-#{SecureRandom.hex(3)}@example.com", full_name: 'Iso Owner')
  end

  it 'does not expose foreign student data via direct show URL' do
    own = create_student_via_ui!(
      first_name: 'Mine',
      last_name: 'Kid',
      email: "mine-#{SecureRandom.hex(2)}@example.com"
    )
    foreign = create_individual_workspace!(full_name: 'Other Iso')
    foreign_student = create_individual_student!(
      workspace: foreign,
      teacher: foreign.owner.teacher_profile,
      index: 1,
      first_name: 'SecretForeign'
    )

    visit student_path(id: foreign_student.id)
    expect(page).to have_content(I18n.t('app.students.not_found_title'), wait: 10)
    expect(page).not_to have_content('SecretForeign')
    expect(page).not_to have_content(foreign_student.user.email)
    expect(page.html).not_to include(foreign_student.user.email)

    visit student_path(id: own.id)
    expect(page).to have_content('Mine')
  end

  it 'does not archive a foreign student via delete dialog URL' do
    foreign = create_individual_workspace!(full_name: 'Other Del')
    foreign_student = create_individual_student!(
      workspace: foreign,
      teacher: foreign.owner.teacher_profile,
      index: 2,
      first_name: 'KeepAlive'
    )

    visit delete_dialog_students_path(student_id: foreign_student.id)
    if page.has_button?(I18n.t('app.students.delete_confirm'), wait: 2)
      click_button I18n.t('app.students.delete_confirm')
    end
    expect(foreign_student.reload).not_to be_archived
  end

  it 'handles teachers index for individual without school teacher-management chrome' do
    visit teachers_path
    expect(page).to have_current_path(teachers_path, wait: 10).or have_content(/викладач|teacher/i)
    # Individual cannot manage school teachers via nav; page should not offer "invite school teacher" school flow as primary
    expect(page).not_to have_link(I18n.t('app.nav.teachers'))
  end

  it 'cannot complete a foreign workspace lesson via outcome dialog URL' do
    setup_math_catalog_via_ui!
    student = create_student_via_ui!(
      first_name: 'Own',
      last_name: 'L',
      email: "ownl-#{SecureRandom.hex(2)}@example.com",
      price_uah: 500
    )
    ensure_uah_currency!
    create_lesson_via_calendar_ui!(student:, date: 3.days.from_now.to_date.iso8601)

    foreign = create_individual_workspace!(full_name: 'Other Lesson')
    foreign_teacher = foreign.owner.teacher_profile
    foreign_subject = create(:subject, workspace: foreign, teacher_profile: foreign_teacher, name: 'X')
    foreign_type = create(:lesson_type, subject: foreign_subject, name: 'Individual', mode: :individual)
    foreign_student = create_individual_student!(workspace: foreign, teacher: foreign_teacher, index: 3)
    foreign_lesson = create_individual_lesson!(
      teacher: foreign_teacher,
      subject_record: foreign_subject,
      lesson_type: foreign_type,
      student: foreign_student,
      starts_at: 2.days.ago.change(hour: 10)
    )

    visit complete_dialog_lesson_path(id: foreign_lesson.id)
    expect(foreign_lesson.reload).not_to be_completed
  end
end
