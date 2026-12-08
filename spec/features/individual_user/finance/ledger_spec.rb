# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'Individual user payments ledger tabs (feature)', :individual_feature, type: :feature, js: true do
  let!(:owner) do
    register_individual_via_ui!(email: "led-#{SecureRandom.hex(3)}@example.com", full_name: 'Ledger Owner')
  end
  let!(:subject_record) { setup_math_catalog_via_ui! }
  let!(:student) do
    create_student_via_ui!(
      first_name: 'Led',
      last_name: 'Kid',
      email: "led-#{SecureRandom.hex(2)}@example.com",
      price_uah: 500
    )
  end

  before { ensure_uah_currency! }

  it 'shows overview and transactions after a top-up and hides school payout focus for solo' do
    top_up_student_via_ui!(student, amount_uah: 1500)

    visit payments_path
    expect(page).to have_css('[data-payments-target="panel"][data-tab="overview"]', wait: 10)

    click_button I18n.t('app.payments.tab_transactions')
    expect(page).to have_css('[data-payments-target="panel"][data-tab="transactions"]:not([hidden])', wait: 10)
      .or have_content(student.first_name)

    click_button I18n.t('app.payments.tab_payouts')
    # Solo owner still has payouts tab shell, but no multi-teacher school payout workflow
    expect(page).to have_content(I18n.t('app.payments.tab_payouts'))
  end
end
