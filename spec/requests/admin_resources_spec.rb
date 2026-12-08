# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'ActiveAdmin resources' do
  let(:admin_user) { create(:admin_user) }

  before { sign_in admin_user, scope: :admin_user }

  %i[
    admin_root_path
    admin_workspaces_path
    admin_users_path
    admin_currencies_path
    admin_student_profiles_path
    admin_teacher_profiles_path
    admin_subjects_path
    admin_lesson_types_path
    admin_lessons_path
    admin_teacher_absences_path
    admin_student_lesson_type_prices_path
    admin_homeworks_path
    admin_homework_students_path
    admin_homework_responses_path
    admin_materials_path
    admin_material_students_path
    admin_student_transactions_path
    admin_teacher_earnings_path
    admin_teacher_payouts_path
    admin_teacher_payout_allocations_path
  ].each do |route_name|
    it "loads #{route_name}" do
      get send(route_name)

      expect(response).to have_http_status(:ok)
    end
  end
end
