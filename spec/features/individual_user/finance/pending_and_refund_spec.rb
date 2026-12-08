# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'Individual user pending payments and refunds (feature)', :individual_feature, type: :feature, js: true do
  let!(:owner) do
    register_individual_via_ui!(email: "pend-#{SecureRandom.hex(3)}@example.com", full_name: 'Pending Owner')
  end
  let!(:subject_record) { setup_math_catalog_via_ui! }
  let!(:student) do
    create_student_via_ui!(
      first_name: 'Pend',
      last_name: 'Kid',
      email: "pend-#{SecureRandom.hex(2)}@example.com",
      price_uah: 500
    )
  end

  before { ensure_uah_currency! }

  def open_top_up!
    visit payments_path
    click_button I18n.t('app.payments.tab_balances')
    row = all('tr.pay__row').find { |node| node.text.include?('Pend') && node.text.include?('Kid') }
    within(row) { click_button I18n.t('app.payments.add_funds') }
    expect(page).to have_css('[data-payments-target="paymentAmount"]', wait: 10)
  end

  it 'records a pending top-up without changing balance, then confirms it' do
    before = balance_for(student)
    open_top_up!
    find('[data-payments-target="paymentAmount"]').set('1500')
    find('button[data-payments-target="paymentStatusBtn"][data-status="pending"]').click
    find('[data-payments-target="paymentSubmit"]').click
    expect(page).to have_css('[data-payments-target="paymentReviewStep"]:not([hidden])', wait: 10)
    find('[data-payments-target="paymentSubmit"]').click
    expect(page).to have_css('[data-payments-target="toast"]:not([hidden])', wait: 10)
    expect(balance_for(student.reload)).to eq(before)

    visit payments_path
    click_button I18n.t('app.payments.tab_transactions')
    expect(page).to have_css('button[data-action="payments#confirmPending"]', wait: 10)
    find('button[data-action="payments#confirmPending"]', match: :first).click
    expect(page).to have_css('[data-payments-target="toast"]:not([hidden])', wait: 10)

    deadline = Process.clock_gettime(Process::CLOCK_MONOTONIC) + 12
    loop do
      break if balance_for(student.reload) == before + 150_000
      break if Process.clock_gettime(Process::CLOCK_MONOTONIC) > deadline

      sleep 0.4
    end
    expect(balance_for(student.reload)).to eq(before + 150_000)
  end

  it 'rejects a pending top-up without changing balance' do
    before = balance_for(student)
    open_top_up!
    find('[data-payments-target="paymentAmount"]').set('900')
    find('button[data-payments-target="paymentStatusBtn"][data-status="pending"]').click
    find('[data-payments-target="paymentSubmit"]').click
    find('[data-payments-target="paymentSubmit"]').click
    expect(page).to have_css('[data-payments-target="toast"]:not([hidden])', wait: 10)

    visit payments_path
    click_button I18n.t('app.payments.tab_transactions')
    find('button[data-action="payments#rejectPending"]', match: :first).click
    sleep 1
    expect(balance_for(student.reload)).to eq(before)
  end

  it 'refunds a confirmed payment and reduces balance' do
    top_up_student_via_ui!(student, amount_uah: 2000)
    before = balance_for(student.reload)

    visit payments_path
    click_button I18n.t('app.payments.tab_transactions')
    expect(page).to have_css('button[data-action="payments#openRefund"]', wait: 10)
    find('button[data-action="payments#openRefund"]', match: :first).click

    expect(page).to have_css('[data-payments-target="refundModal"]:not([hidden])', wait: 10)
    amount = find('[data-payments-target="refundAmount"]')
    amount.set('500')
    page.execute_script(
      "arguments[0].value='500'; arguments[0].dispatchEvent(new Event('input',{bubbles:true}));",
      amount.native
    )
    find('button[data-action="payments#saveRefund"]').click

    deadline = Process.clock_gettime(Process::CLOCK_MONOTONIC) + 12
    loop do
      break if balance_for(student.reload) == before - 50_000
      break if Process.clock_gettime(Process::CLOCK_MONOTONIC) > deadline

      sleep 0.4
    end
    expect(balance_for(student.reload)).to eq(before - 50_000)
  end
end
