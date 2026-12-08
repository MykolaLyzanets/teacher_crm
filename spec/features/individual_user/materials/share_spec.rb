# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'Individual user material sharing (feature)', :individual_feature, type: :feature, js: true do
  let!(:owner) do
    register_individual_via_ui!(email: "share-#{SecureRandom.hex(3)}@example.com", full_name: 'Share Owner')
  end
  let!(:student) do
    create_student_via_ui!(
      first_name: 'Sharee',
      last_name: 'Kid',
      email: "sharee-#{SecureRandom.hex(2)}@example.com"
    )
  end

  it 'shares a library material with a student via materials page' do
    visit materials_path
    within(first('.materials-page__form')) do
      fill_in 'title', with: 'Shared worksheet'
      fill_in 'external_url', with: 'https://example.com/ws.pdf'
      click_button I18n.t('app.lessons.add_material_link')
    end
    expect(page).to have_content('Shared worksheet', wait: 10)
    material = Material.order(:id).last

    visit materials_path(student_id: student.id)
    expect(page).to have_css('select[name="material_id"]', wait: 10)
    select 'Shared worksheet', from: 'material_id'
    click_button I18n.t('app.students.share_material')

    expect(page).to have_content(/Shared worksheet|Sharee|поділ|shared/i, wait: 10)
    expect(MaterialStudent.where(material_id: material.id, student_id: student.id)).to exist
  end
end
