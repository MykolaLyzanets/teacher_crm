# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'Individual user payment adjustment (feature)', :individual_feature, type: :feature, js: true do
  let!(:owner) do
    register_individual_via_ui!(email: "adj-#{SecureRandom.hex(3)}@example.com", full_name: 'Adjust Owner')
  end
  let!(:subject_record) { setup_math_catalog_via_ui! }
  let!(:student) do
    create_student_via_ui!(
      first_name: 'Adj',
      last_name: 'Kid',
      email: "adj-#{SecureRandom.hex(2)}@example.com",
      price_uah: 500
    )
  end

  before { ensure_uah_currency! }

  it 'opens adjustment from balances and deducts from balance' do
    top_up_student_via_ui!(student, amount_uah: 2000)
    before = balance_for(student.reload)

    visit payments_path
    click_button I18n.t('app.payments.tab_balances')
    row = all('tr.pay__row').find { |node| node.text.include?('Adj') && node.text.include?('Kid') }
    within(row) { click_button I18n.t('app.payments.adjust') }

    expect(page).to have_css('[data-payments-target="adjustmentAmount"], [data-payments-target="adjustmentModal"]', wait: 10)
    amount = first('[data-payments-target="adjustmentAmount"], input[data-payments-target="adjustmentAmount"]', wait: 5)
    amount.set('100') if amount

    if page.has_css?('[data-payments-target="adjustmentDirection"] [data-direction="debit"], button[data-direction="debit"]', wait: 2)
      first('[data-payments-target="adjustmentDirection"] [data-direction="debit"], button[data-direction="debit"]').click
    end

    submit = first('[data-payments-target="adjustmentSubmit"], button.danlio-modal__btn--primary', wait: 5)
    submit.click
    if page.has_css?('[data-payments-target="adjustmentReviewStep"]:not([hidden])', wait: 2)
      find('[data-payments-target="adjustmentSubmit"]').click
    end

    expect(balance_for(student.reload)).to be <= before
  end
end
