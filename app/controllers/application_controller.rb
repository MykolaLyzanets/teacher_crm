# frozen_string_literal: true

class ApplicationController < ActionController::Base
  include Localable

  protect_from_forgery with: :exception
  layout :layout_by_resource

  def after_sign_in_path_for(resource)
    return admin_root_path if resource.is_a?(AdminUser)

    resource.try(:student?) ? student_calendar_path : dashboard_path
  end

  def after_sign_out_path_for(resource_or_scope)
    if resource_or_scope == :admin_user || resource_or_scope.is_a?(AdminUser)
      return new_admin_user_session_path
    end

    new_user_session_path
  end

  private

  def layout_by_resource
    devise_controller? ? 'auth' : 'application'
  end
end
