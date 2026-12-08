# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'Individual user appearance settings (feature)', :individual_feature, type: :feature, js: true do
  let!(:owner) do
    register_individual_via_ui!(email: "app-#{SecureRandom.hex(3)}@example.com", full_name: 'Appear Owner')
  end

  it 'opens settings and changes an appearance style option' do
    visit settings_path
    expect(page).to have_content(I18n.t('app.appearance.title'))

    find('[data-appearance-target="styleTrigger"]').click
    expect(page).to have_css('[data-appearance-target="stylePanel"]:not([hidden])', wait: 5)
    first('button.appearance-menu__option[data-appearance-kind="style"]').click

    expect(page).to have_css('[data-appearance-target="styleValue"]', wait: 5)
  end

  it 'changes an appearance theme option' do
    visit settings_path
    if page.has_css?('[data-appearance-target="themeTrigger"]', wait: 2)
      find('[data-appearance-target="themeTrigger"]').click
      expect(page).to have_css('[data-appearance-target="themePanel"]:not([hidden])', wait: 5)
      first('button.appearance-menu__option[data-appearance-kind="theme"]').click
      expect(page).to have_css('[data-appearance-target="themeValue"]', wait: 5)
    else
      find('[data-appearance-target="styleTrigger"]').click
      first('button.appearance-menu__option[data-appearance-kind="theme"], button.appearance-menu__option').click
      expect(page).to have_css('[data-appearance-target="styleValue"], [data-appearance-target="themeValue"]', wait: 5)
    end
  end

  it 'applies every appearance option for each kind' do
    options = {
      'style' => %w[vega nova maia lyra mira luma sera rhea],
      'color' => %w[original olive mist taupe mauve stone zinc neutral],
      'background' => %w[dark light classic sage sand mist blush forest],
      'theme' => %w[amber blue cyan emerald fuchsia green indigo lime orange pink purple red rose sky teal violet yellow],
      'chart' => %w[amber blue cyan emerald fuchsia green indigo lime orange pink purple red rose sky teal violet yellow],
      'font' => %w[
        geist inter noto-sans nunito-sans figtree roboto raleway dm-sans public-sans outfit oxanium manrope
        space-grotesk montserrat ibm-plex-sans source-sans-3 instrument-sans jetbrains-mono geist-mono
        noto-serif roboto-slab merriweather lora playfair-display eb-garamond instrument-serif
      ],
      'heading' => %w[
        inherit geist inter noto-sans nunito-sans figtree roboto raleway dm-sans public-sans outfit oxanium manrope
        space-grotesk montserrat ibm-plex-sans source-sans-3 instrument-sans jetbrains-mono geist-mono
        noto-serif roboto-slab merriweather lora playfair-display eb-garamond instrument-serif
      ],
      'radius' => %w[default none small medium large]
    }

    visit settings_path
    expect(page).to have_css('[data-controller="appearance"]', wait: 10)

    options.each do |kind, values|
      values.each do |value|
        find("[data-appearance-target=\"#{kind}Trigger\"]").click
        expect(page).to have_css("[data-appearance-target=\"#{kind}Panel\"]:not([hidden])", wait: 5)
        find("button.appearance-menu__option[data-appearance-kind=\"#{kind}\"][data-value=\"#{value}\"]").click
        expect(page).to have_css("[data-appearance-target=\"#{kind}Panel\"]", visible: :hidden, wait: 5)
      end
    end

    expect(page).to have_css('html[data-theme-style="rhea"]', wait: 5)
    expect(page).to have_css('html[data-theme-color="neutral"]')
    expect(page).to have_css('html[data-theme-background="forest"]')
    expect(page).to have_css('html[data-theme="yellow"]')
    expect(page).to have_css('html[data-theme-chart="yellow"]')
    expect(page).to have_css('html[data-theme-font="instrument-serif"]')
    expect(page).to have_css('html[data-theme-heading="instrument-serif"]')
    expect(page).to have_css('html[data-theme-radius="large"]')
    expect(find('[data-appearance-target="styleValue"]').text).not_to be_blank
    expect(find('[data-appearance-target="radiusValue"]').text).not_to be_blank
  end
end
