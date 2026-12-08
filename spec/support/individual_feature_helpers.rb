# frozen_string_literal: true

require_relative 'individual_user_helpers'

module IndividualFeatureHelpers
  PASSWORD = 'Secret1pass!'

  def register_individual_via_ui!(
    email: "solo-#{SecureRandom.hex(4)}@example.com",
    full_name: 'Олена Соло',
    password: PASSWORD
  )
    visit new_user_registration_path
    choose('individual', allow_label_click: true) if page.has_field?('individual', type: 'radio', wait: 2)

    fill_in 'user_full_name', with: full_name
    fill_in 'user_email', with: email
    fill_in 'user_password', with: password
    fill_in 'user_password_confirmation', with: password
    check 'terms', allow_label_click: true

    expect(page).to have_button(I18n.t('registrations.submit'), disabled: false)
    click_button I18n.t('registrations.submit')

    expect(page).to have_current_path(dashboard_path, wait: 15)
    User.find_by!(email: email)
  end

  def fill_student_form!(first_name:, last_name:, email:, phone: nil, status: nil)
    fill_in 'first_name', with: first_name
    fill_in 'last_name', with: last_name
    fill_in 'email', with: email
    fill_in 'phone', with: phone if phone.present?
    select I18n.t("app.statuses.#{status}"), from: 'status' if status.present?
  end

  def create_student_via_ui!(first_name:, last_name:, email:, phone: nil, price_uah: nil)
    visit new_student_path
    fill_student_form!(first_name:, last_name:, email:, phone:)
    uncheck 'invite_to_workspace' if page.has_field?('invite_to_workspace', type: 'checkbox', wait: 1)

    if price_uah.present? && page.has_css?('[data-student-lesson-pricing-target="typeSelect"] option', minimum: 2, wait: 3)
      type_select = find('[data-student-lesson-pricing-target="typeSelect"]')
      option = type_select.all('option').find { |node| node.value.present? }
      type_select.select(option.text)
      find('[data-student-lesson-pricing-target="priceInput"]').set(price_uah.to_s)
      click_button I18n.t('app.students.lesson_prices_form.add_btn')
      expect(page).to have_css('.sp-pricing__list li, .sp-pricing__row', wait: 5)
    end

    before_ids = StudentProfile.pluck(:id)
    first('button[type="submit"][form="student-form"], button[data-students-target="submitBtn"]').click
    expect(page).to have_current_path(%r{/students/\d+}, wait: 15)
    student = StudentProfile.where.not(id: before_ids).order(:id).last
    expect(student).to be_present
    expect(student.first_name).to eq(first_name)
    student
  end

  def setup_math_catalog_via_ui!
    visit settings_lesson_types_path
    expect(page).to have_css('[data-lesson-types-target="newSubject"]', wait: 10)

    find('[data-lesson-types-target="newSubject"]').set('Math')
    click_button I18n.t('app.lesson_types.add_lesson')
    expect(page).to have_css('.lt-subject__name', text: 'Math', wait: 10)

    find('button.lt-add-type', text: I18n.t('app.lesson_types.add_lesson_type')).click
    expect(page).to have_css('[data-lesson-types-target="name"]', wait: 10)

    if page.has_button?(I18n.t('app.lesson_types.preset_individual'), wait: 2)
      click_button I18n.t('app.lesson_types.preset_individual')
    else
      find('[data-lesson-types-target="name"]').set('Individual')
      find('[data-lesson-types-target="duration"]').set('60')
    end

    find('[data-lesson-types-target="dialogSubmit"]').click

    expect(page).to have_css('.lt-subject', text: /Individual|Індивідуальний/, wait: 10)
    Subject.find_by!(name: 'Math')
  end

  def create_lesson_via_calendar_ui!(student:, date:, start_time: '10:00', end_time: '11:00', notes: nil)
    attempts = 0
    begin
      attempts += 1
      before_ids = Lesson.pluck(:id)
      visit calendar_path
      click_link I18n.t('app.calendar.create_lesson'), match: :first
      expect(page).to have_css('[data-calendar-target="drawerSubmit"]', wait: 10)

      subject_select = find('[data-calendar-target="draftSubject"]', visible: :all, wait: 10)
      expect(page).to have_css('[data-calendar-target="draftSubject"] option', minimum: 2, wait: 10, visible: :all)
      option = subject_select.all('option', visible: :all).find { |node| node.text.include?('Math') || (node.value.present? && node.value != '') }
      page.execute_script(
        "arguments[0].value=arguments[1]; arguments[0].dispatchEvent(new Event('change',{bubbles:true}));",
        subject_select.native,
        option.value
      )

      type_select = find('[data-calendar-target="draftLessonType"]', visible: :all, wait: 10)
      expect(page).to have_css('[data-calendar-target="draftLessonType"] option[value]:not([value=""])', wait: 10, visible: :all)
      type_option = type_select.all('option', visible: :all).find { |node| node.value.present? }
      page.execute_script(
        "arguments[0].value=arguments[1]; arguments[0].dispatchEvent(new Event('change',{bubbles:true}));",
        type_select.native,
        type_option.value
      )

      find('[data-calendar-target="studentTrigger"]').click
      within('[data-calendar-target="studentMenu"]', wait: 5) do
        query = "#{student.first_name} #{student.last_name}".strip
        find('[data-calendar-target="studentQuery"]').set(query)
        option = all('[data-calendar-target="studentList"] [role="option"], [data-calendar-target="studentList"] button', wait: 5).find do |node|
          node.text.include?(student.first_name) && node.text.include?(student.last_name.to_s)
        end
        raise Capybara::ElementNotFound, "Student option not found for #{query}" if option.nil?

        option.click
      end

      set_input_value!('[data-calendar-target="draftDate"]', date)
      set_input_value!('[data-calendar-target="draftStart"]', start_time)
      set_input_value!('[data-calendar-target="draftEnd"]', end_time)
      find('[data-calendar-target="draftNotes"]').set(notes) if notes.present?

      submit = find('[data-calendar-target="drawerSubmit"]', wait: 5)
      expect(submit[:disabled]).not_to eq('true')
      submit.click

      expect(page).to have_no_css('[data-calendar-target="drawerSubmit"]', wait: 15)
      Lesson.where.not(id: before_ids).order(:id).last || raise('Lesson was not created')
    rescue StandardError
      raise if attempts >= 2

      retry
    end
  end

  def set_input_value!(selector, value)
    node = find(selector, visible: :all)
    page.execute_script(
      "arguments[0].value = arguments[1]; arguments[0].dispatchEvent(new Event('input', { bubbles: true })); arguments[0].dispatchEvent(new Event('change', { bubbles: true }));",
      node.native,
      value
    )
  end

  def top_up_student_via_ui!(student, amount_uah:)
    visit payments_path
    click_button I18n.t('app.payments.tab_balances')
    expect(page).to have_content(student.first_name, wait: 10)

    row = all('tr.pay__row').find do |node|
      node.text.include?(student.first_name) && node.text.include?(student.last_name.to_s)
    end
    raise Capybara::ElementNotFound, "Payment row not found for #{student.first_name}" if row.nil?

    within(row) { click_button I18n.t('app.payments.add_funds') }

    expect(page).to have_css('[data-payments-target="paymentAmount"]', wait: 10)
    find('[data-payments-target="paymentAmount"]').set(amount_uah.to_s)

    method = find('[data-payments-target="paymentMethod"]', wait: 5)
    cash = method.all('option').find { |opt| opt.text.match?(/Готівка|Cash/i) }
    method.select(cash.text) if cash

    submit = find('[data-payments-target="paymentSubmit"]')
    submit.click
    expect(page).to have_css('[data-payments-target="paymentReviewStep"]:not([hidden])', wait: 10)
    find('[data-payments-target="paymentSubmit"]').click

    expect(page).to have_css('[data-payments-target="toast"]:not([hidden])', wait: 10)
  end

  def complete_lesson_via_ui!(lesson)
    visit lessons_path
    visit complete_dialog_lesson_path(id: lesson.id)
    expect(page).to have_css('[data-lesson-outcome-target="submit"]', wait: 10)

    if page.has_css?('[data-lesson-outcome-target="confirmNegative"]', wait: 2)
      checkbox = find('[data-lesson-outcome-target="confirmNegative"]', visible: :all)
      page.execute_script(
        "arguments[0].checked = true; arguments[0].dispatchEvent(new Event('change', { bubbles: true }));",
        checkbox.native
      )
    end

    find('[data-lesson-outcome-target="submit"]').click

    deadline = Process.clock_gettime(Process::CLOCK_MONOTONIC) + 15
    loop do
      break if lesson.reload.completed?
      error = page.first('[data-lesson-outcome-target="formError"]', wait: 0.2) rescue nil
      if error && error.text.present? && !error[:hidden]
        raise "Complete lesson failed in UI: #{error.text}"
      end
      break if Process.clock_gettime(Process::CLOCK_MONOTONIC) > deadline

      sleep 0.3
    end
    expect(lesson.reload).to be_completed
    lesson
  end

  def cancel_lesson_via_ui!(lesson, charge: false)
    reason = charge ? 'student_late' : 'teacher_cancelled'
    visit lessons_path
    visit cancel_dialog_lesson_path(id: lesson.id, reason:)
    expect(page).to have_css('[data-lesson-outcome-target="submit"]', wait: 10)

    if charge
      find('[data-lesson-outcome-target="chargeCard"][data-charge="charge"]').click
      expect(page).to have_css('[data-lesson-outcome-target="chargeCard"][data-charge="charge"].is-selected', wait: 5)
      expect(page).to have_content(/₴\s*500|500/, wait: 5)
    else
      find('[data-lesson-outcome-target="chargeCard"][data-charge="no_charge"]').click
    end

    submit = find('[data-lesson-outcome-target="submit"]')
    expect(submit[:disabled]).not_to eq('true')
    submit.click

    # Wait for either dialog close/reload or an error message from the outcome controller.
    deadline = Process.clock_gettime(Process::CLOCK_MONOTONIC) + 15
    loop do
      break if lesson.reload.cancelled?
      error = page.first('[data-lesson-outcome-target="formError"]', wait: 0.2) rescue nil
      if error && error.text.present? && !error[:hidden]
        raise "Cancel lesson failed in UI: #{error.text}"
      end
      break if Process.clock_gettime(Process::CLOCK_MONOTONIC) > deadline

      sleep 0.3
    end
    expect(lesson.reload).to be_cancelled, "Lesson remained #{lesson.status}; page=#{page.text[0, 500]}"
    lesson
  end

  def assign_homework_via_ui!(title:, instructions: 'Practice')
    visit homework_path
    first('button[data-action="homework#openAdd"]').click
    expect(page).to have_css('button.homework-page__lesson-btn', wait: 10), page.text[0, 400]
    first('button.homework-page__lesson-btn').click
    expect(page).to have_css('[data-homework-target="formModal"]:not([hidden])', wait: 10)
    expect(page).to have_css('[data-homework-target="formSubmit"]', wait: 10)

    find('[data-homework-target="formName"]').set(title)
    find('[data-homework-target="formInstructions"]').set(instructions)
    due = 1.week.from_now.to_date.iso8601
    due_field = find('[data-homework-target="formDueDate"]')
    due_field.set(due)
    page.execute_script(
      "arguments[0].value=arguments[1]; arguments[0].dispatchEvent(new Event('input',{bubbles:true})); arguments[0].dispatchEvent(new Event('change',{bubbles:true}));",
      due_field.native,
      due
    )

    before = Homework.count
    find('[data-homework-target="formSubmit"]').click
    deadline = Process.clock_gettime(Process::CLOCK_MONOTONIC) + 12
    loop do
      break if Homework.count > before

      messages = []
      page.all('[data-homework-target="formError"], [data-homework-target="formDueError"]', wait: 0.1).each do |node|
        messages << node.text if node.text.present?
      end
      raise "Homework save UI error: #{messages.join(' / ')}" if messages.any?
      break if Process.clock_gettime(Process::CLOCK_MONOTONIC) > deadline

      sleep 0.3
    end
    expect(Homework.count).to be > before
    Homework.order(:id).last
  end

  def balance_for(student)
    Finance::StudentBalance.new(student_profile: student).balance_cents
  end
end

RSpec.configure do |config|
  config.include IndividualFeatureHelpers, :individual_feature
  config.include IndividualUserHelpers, :individual_feature
end
