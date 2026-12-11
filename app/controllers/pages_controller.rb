# frozen_string_literal: true

class PagesController < AppController
  PAGE_KEYS = %w[homework materials reports messages].freeze

  def show
    key = params[:page].to_s.presence || params[:id].to_s
    @page_key = key

    @page = if PAGE_KEYS.include?(key)
              {
                title: I18n.t("app.pages.#{key}.title"),
                description: I18n.t("app.pages.#{key}.description"),
                icon: {
                  'homework' => 'book-2',
                  'materials' => 'folder',
                  'reports' => 'chart-bar',
                  'messages' => 'message-circle'
                }[key]
              }
            else
              {
                title: key.titleize.presence || 'Page',
                description: I18n.t('app.pages.coming_soon_text'),
                icon: 'dashboard'
              }
            end
  end
end
