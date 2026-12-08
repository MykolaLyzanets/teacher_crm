# frozen_string_literal: true

FactoryBot.define do
  factory :admin_user do
    sequence(:email) { |n| "platform_admin_#{n}@example.com" }
    password { 'password123' }
    password_confirmation { 'password123' }
  end
end
