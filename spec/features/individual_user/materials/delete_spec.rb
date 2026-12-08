# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'Individual user materials deletion (feature)', :individual_feature, type: :feature, js: true do
  let!(:owner) do
    register_individual_via_ui!(email: "matdel-#{SecureRandom.hex(3)}@example.com", full_name: 'Mat Delete')
  end

  def add_link_material!(title:)
    visit materials_path
    within(first('.materials-page__form')) do
      fill_in 'title', with: title
      fill_in 'external_url', with: "https://example.com/#{SecureRandom.hex(2)}"
      click_button I18n.t('app.lessons.add_material_link')
    end
    expect(page).to have_content(title, wait: 10)
    Material.where(workspace_id: owner.workspace_id, title:).order(:id).last
  end

  it 'cancels deletion when the confirm panel is dismissed' do
    material = add_link_material!(title: 'Keep Me Material')

    visit materials_path
    item = find('.materials-page__item', text: 'Keep Me Material', wait: 10)
    within(item) do
      click_button I18n.t('app.materials.delete')
      expect(page).to have_content(I18n.t('app.materials.delete_confirm'), wait: 5)
      click_button I18n.t('app.common.cancel')
      expect(page).to have_no_content(I18n.t('app.materials.delete_confirm'), wait: 5)
    end

    expect(page).to have_content('Keep Me Material', wait: 5)
    expect(Material.exists?(material.id)).to be(true)
  end

  it 'deletes a material after confirmation and updates the library UI' do
    material = add_link_material!(title: 'Delete Me Material')
    add_link_material!(title: 'Other Material')

    visit materials_path
    item = find('.materials-page__item', text: 'Delete Me Material', wait: 10)
    within(item) do
      click_button I18n.t('app.materials.delete')
      expect(page).to have_content(I18n.t('app.materials.delete_confirm'), wait: 5)
      click_button I18n.t('app.materials.delete')
    end

    expect(page).to have_no_content('Delete Me Material', wait: 10)
    expect(page).to have_content('Other Material')
    expect(Material.exists?(material.id)).to be(false)
  end
end
