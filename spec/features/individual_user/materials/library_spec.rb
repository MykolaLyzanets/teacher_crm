# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'Individual user materials library (feature)', :individual_feature, type: :feature, js: true do
  let!(:owner) do
    register_individual_via_ui!(email: "mat-#{SecureRandom.hex(3)}@example.com", full_name: 'Mat Owner')
  end

  it 'shows empty library then adds a link material' do
    visit materials_path
    expect(page).to have_content(I18n.t('app.materials.library_empty'))

    within(first('.materials-page__form')) do
      fill_in 'title', with: 'Grammar PDF link'
      fill_in 'external_url', with: 'https://example.com/grammar.pdf'
      click_button I18n.t('app.lessons.add_material_link')
    end

    expect(page).to have_content('Grammar PDF link', wait: 10)
    expect(Material.where(workspace_id: owner.workspace_id).count).to eq(1)
  end

  it 'rejects a link material without URL' do
    visit materials_path
    within(first('.materials-page__form')) do
      fill_in 'title', with: 'Broken'
      click_button I18n.t('app.lessons.add_material_link')
    end
    expect(Material.where(workspace_id: owner.workspace_id).count).to eq(0)
  end

  it 'uploads a file material' do
    visit materials_path
    file = Tempfile.new(['notes', '.txt'])
    file.write('hello material')
    file.flush

    within(all('.materials-page__form').last) do
      attach_file 'file', file.path
      fill_in 'title', with: 'Uploaded notes'
      click_button I18n.t('app.lessons.add_material')
    end

    expect(page).to have_content('Uploaded notes', wait: 10)
    expect(Material.where(workspace_id: owner.workspace_id).count).to be >= 1
  ensure
    file.close!
  end
end
