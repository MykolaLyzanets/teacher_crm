# frozen_string_literal: true

FactoryBot.define do
  factory :student_note do
    student_profile
    author { student_profile.workspace.owner }
    content { 'Discussed homework gaps and next speaking goals.' }
  end
end
