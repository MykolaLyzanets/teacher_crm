# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'Individual user materials open link (feature)', :individual_feature, type: :feature, js: true do
  let!(:owner) do
    register_individual_via_ui!(email: "matopen-#{SecureRandom.hex(3)}@example.com", full_name: 'Mat Open')
  end

  it 'lists an external link material with a navigable href' do
    visit materials_path
    within(first('.materials-page__form')) do
      fill_in 'title', with: 'External PDF'
      fill_in 'external_url', with: 'https://example.com/lesson.pdf'
      click_button I18n.t('app.lessons.add_material_link')
    end

    expect(page).to have_content('External PDF', wait: 10)
    link = find('a[href*="example.com"]', match: :first)
    expect(link[:href]).to include('example.com')
  end
end
