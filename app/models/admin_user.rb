# frozen_string_literal: true

class AdminUser < ApplicationRecord
  DEVISE_SEARCH_EXCLUSIONS = %w[encrypted_password reset_password_token reset_password_sent_at
                                remember_created_at].freeze

  devise :database_authenticatable,
         :recoverable, :rememberable, :validatable

  def self.ransack_excluded_attributes
    DEVISE_SEARCH_EXCLUSIONS
  end
end
