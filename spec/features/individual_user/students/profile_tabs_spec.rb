# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'Individual user student profile tabs (feature)', :individual_feature, type: :feature, js: true do
  let!(:owner) do
    register_individual_via_ui!(email: "tabs-#{SecureRandom.hex(3)}@example.com", full_name: 'Tabs Owner')
  end
  let!(:subject_record) { setup_math_catalog_via_ui! }
  let!(:student) do
    create_student_via_ui!(
      first_name: 'Tabby',
      last_name: 'Kid',
      email: "tabby-#{SecureRandom.hex(2)}@example.com",
      price_uah: 500
    )
  end

  it 'switches profile tabs and creates a note' do
    visit student_path(id: student.id)
    expect(page).to have_content('Tabby')

    find('#student-tab-lessons').click
    expect(page).to have_css('#student-panel-lessons:not([hidden])', wait: 5)

    find('#student-tab-homework').click
    expect(page).to have_css('#student-panel-homework:not([hidden])', wait: 5)

    find('#student-tab-payments').click
    expect(page).to have_css('#student-panel-payments:not([hidden])', wait: 5)

    find('#student-tab-notes').click
    expect(page).to have_css('#student-panel-notes:not([hidden])', wait: 5)
    fill_in 'content', with: 'Important note about Tabby'
    click_button I18n.t('app.students.save_note')
    expect(page).to have_content('Important note about Tabby', wait: 10)
    expect(StudentNote.where(student_id: student.id).count).to eq(1)
  end

  it 'rejects blank notes' do
    visit student_path(id: student.id, tab: 'notes')
    click_button I18n.t('app.students.save_note')
    expect(StudentNote.where(student_id: student.id).count).to eq(0)
  end

  it 'changes status via status menu and opens create-lesson drawer' do
    visit student_path(id: student.id)
    find('[data-students-target="statusButton"]').click
    find('[data-students-target="statusMenu"] button[data-status="paused"]').click
    expect(student.reload).to be_paused
    visit student_path(id: student.id)
    expect(page).to have_css('.status-badge', text: I18n.t('app.statuses.paused'), wait: 10)

    click_link I18n.t('app.students.create_lesson'), match: :first
    expect(page).to have_css('[data-calendar-target="drawerSubmit"]', wait: 10)
  end


  it 'opens share material from more-actions menu' do
    visit student_path(id: student.id)
    find('[data-students-target="menuButton"]').click
    click_button I18n.t('app.students.share_material')
    expect(page).to have_current_path(materials_path, wait: 10).or have_content(I18n.t('app.materials.library_title'))
  end
end
