# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'Individual user materials and settings', :individual_user, type: :request do
  let!(:workspace) { create_individual_workspace!(full_name: 'Materials Owner') }
  let(:owner) { workspace.owner }
  let(:teacher) { owner.teacher_profile }
  let!(:student) { create_individual_student!(workspace:, teacher:, index: 1) }

  before { sign_in owner }

  it 'shares a library material with an own student' do
    material = create(:material, workspace:, teacher:)

    expect do
      post share_student_material_path(student_id: student.id), params: { material_id: material.id }
    end.to change(MaterialStudent, :count).by(1)

    expect(response).to redirect_to(student_path(student))
    expect(MaterialStudent.last).to have_attributes(material_id: material.id, student_id: student.id)
  end

  it 'does not share material with a foreign student' do
    foreign = create_individual_workspace!(full_name: 'Other Materials')
    foreign_student = create_individual_student!(
      workspace: foreign,
      teacher: foreign.owner.teacher_profile,
      index: 2
    )
    material = create(:material, workspace:, teacher:)

    expect do
      post share_student_material_path(student_id: foreign_student.id), params: { material_id: material.id }
    end.not_to change(MaterialStudent, :count)
  end

  it 'opens lesson types settings for individual workspace' do
    get settings_lesson_types_path

    expect(response).to have_http_status(:ok)
    expect(response.body).to include(I18n.t('app.lesson_types.active_label_solo')).or include(I18n.t('app.lesson_types.title'))
  end

  it 'opens payments page with own students only' do
    ensure_uah_currency!
    foreign = create_individual_workspace!(full_name: 'Pay Foreign')
    create_individual_student!(
      workspace: foreign,
      teacher: foreign.owner.teacher_profile,
      index: 9,
      first_name: 'HiddenPay'
    )

    get payments_path
    expect(response).to have_http_status(:ok)
    expect(response.body).to include(student.first_name)
    expect(response.body).not_to include('HiddenPay')
  end

  it 'persists appearance preferences' do
    patch appearance_path, params: {
      appearance: {
        style: 'rhea',
        color: 'neutral',
        background: 'forest',
        theme: 'yellow',
        chart: 'yellow',
        font: 'instrument-serif',
        heading: 'instrument-serif',
        radius: 'large'
      }
    }, as: :json

    expect(response).to have_http_status(:ok)
    expect(owner.reload.appearance).to include(
      'style' => 'rhea',
      'color' => 'neutral',
      'radius' => 'large'
    )
  end

  it 'deletes an own library material' do
    material = create(:material, workspace:, teacher:, title: 'Remove me')

    expect do
      delete material_path(id: material.id)
    end.to change(Material, :count).by(-1)

    expect(response).to redirect_to(materials_path)
  end
end
