# frozen_string_literal: true

module Ransackable
  extend ActiveSupport::Concern

  class_methods do
    def ransackable_attributes(_auth_object = nil)
      column_names + ransack_extra_attributes - ransack_excluded_attributes
    end

    def ransackable_associations(_auth_object = nil)
      reflect_on_all_associations.map { |a| a.name.to_s } - ransack_excluded_associations
    end

    def ransack_extra_attributes = []
    def ransack_excluded_attributes = []
    def ransack_excluded_associations = []
  end
end
