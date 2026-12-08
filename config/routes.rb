# frozen_string_literal: true

require 'sidekiq/web'

Rails.application.routes.draw do
  devise_for :admin_users, ActiveAdmin::Devise.config
  ActiveAdmin.routes(self)
  mount LetterOpenerWeb::Engine, at: '/letter_opener' if Rails.env.development?

  authenticate :admin_user do
    mount Sidekiq::Web => '/sidekiq'
  end

  get '(*path)', to: redirect { |_params, request|
    request.original_url.sub('www.', '')
  }, constraints: { host: /^www\./ }

  devise_for :users,
             only: :omniauth_callbacks,
             controllers: { omniauth_callbacks: 'users/omniauth_callbacks' }

  scope '(:locale)', locale: /(#{I18n.available_locales.map(&:to_s).join('|')})/ do
    devise_for :users,
               skip: :omniauth_callbacks,
               controllers: { registrations: 'users/registrations' }

    root 'home#index'

    get 'dashboard', to: 'dashboard#index'

    resources :students, only: %i[index show new create edit update destroy] do
      collection do
        get :assign_dialog
        patch :assign
        get :status_dialog
        patch :bulk_status
        get :delete_dialog
      end
      member do
        get :unassign_dialog
        delete :unassign
      end
      resources :notes, only: :create, controller: 'student_notes'
    end
    resources :teachers, only: %i[index show new create edit update destroy] do
      collection do
        get :delete_dialog
        get :assign_dialog
        get :unassign_dialog
        get :absence_dialog
        get :offering_dialog
        get :archive_lessons_dialog
      end
      member do
        post :cancel_archive_lessons
      end
      resources :absences, only: %i[create update destroy], controller: 'teacher_absences' do
        collection do
          get :preview
        end
        member do
          get :affected_lessons
          get 'lessons/:lesson_id/reschedule_dialog', action: :reschedule_dialog, as: :lesson_reschedule_dialog
          get 'lessons/:lesson_id/reschedule_check', action: :reschedule_check, as: :lesson_reschedule_check
          patch :assign_substitute
          patch :cancel_lesson
          patch 'lessons/:lesson_id/reschedule', action: :reschedule_lesson, as: :lesson_reschedule
          patch :restore_teacher
        end
      end
      resources :subjects, only: %i[index create]
    end
    resources :subjects, only: :update do
      resources :lesson_types, only: %i[index create]
    end
    resources :lesson_types, only: :update
    get 'calendar', to: 'calendar#index'
    get 'calendar/new', to: 'calendar#new', as: :new_calendar
    resources :lessons, only: %i[index show create update destroy] do
      member do
        patch :outcome
        get :complete_dialog
        get :cancel_dialog
        get :delete_dialog
        get :outcome_dialog
      end
      resources :materials, only: :create, controller: 'lesson_materials'
    end
    get 'payments', to: 'payments#index'
    get 'payments/modals', to: 'payments#modals', as: :payments_modals
    post 'payments/student_payment', to: 'payments#create_student_payment', as: :payments_student_payment
    post 'payments/confirm_payment', to: 'payments#confirm_payment', as: :payments_confirm_payment
    post 'payments/reject_payment', to: 'payments#reject_payment', as: :payments_reject_payment
    post 'payments/adjustment', to: 'payments#create_adjustment', as: :payments_adjustment
    post 'payments/teacher_payout', to: 'payments#create_teacher_payout', as: :payments_teacher_payout
    post 'payments/refund', to: 'payments#create_refund', as: :payments_refund
    get 'profile', to: 'profiles#show'
    patch 'profile', to: 'profiles#update'
    put 'profile', to: 'profiles#update'

    patch 'appearance', to: 'appearances#update'

    get 'settings', to: 'settings#index'
    get 'settings/lessons', to: 'settings#lessons', as: :settings_lessons
    get 'settings/lessons/lesson-types', to: 'settings#lesson_types', as: :settings_lesson_types
    get 'settings/lessons/lesson-types/dialog', to: 'settings#lesson_type_dialog', as: :settings_lesson_type_dialog
    get 'settings/lessons/lesson-types/delete-dialog', to: 'settings#lesson_type_delete_dialog', as: :settings_lesson_type_delete_dialog
    get 'settings/lessons/lesson-types/subject-delete-dialog', to: 'settings#lesson_subject_delete_dialog', as: :settings_lesson_subject_delete_dialog

    get 'catalog/subjects', to: 'catalog_subjects#index', as: :catalog_subjects
    post 'catalog/subjects', to: 'catalog_subjects#create'

    scope :student, as: :student do
      get '/', to: 'student_portal#home', as: :root
      get 'home', to: 'student_portal#home'
      get 'calendar', to: 'student_portal#calendar'
      get 'homework', to: 'student_portal#homework'
      get 'homework/assignments/:id', to: 'student_portal/homework_assignments#show', as: :homework_assignment
      get 'materials', to: 'student_portal#materials'
      get 'payments', to: 'student_portal#payments'
      get 'profile', to: 'student_portal#profile'
      get 'notifications', to: 'student_portal#notifications'
    end

    resources :materials, only: %i[index create destroy]
    post 'students/:student_id/materials', to: 'student_materials#create', as: :share_student_material

    get 'homework', to: 'homework#index', as: :homework
    get 'homework/modals', to: 'homework#modals', as: :homework_modals
    resources :homeworks, controller: 'homework', only: %i[show create update] do
      member do
        post :review
      end
    end
    patch 'homework_responses/:id', to: 'homework_responses#update', as: :homework_response
    patch 'homework_responses/:id/submit', to: 'homework_responses#submit', as: :submit_homework_response

    %w[reports messages].each do |page|
      get page, to: 'pages#show', defaults: { page: }, as: page
    end

    match '*path', to: 'home#not_found', via: :all, constraints: lambda { |req|
      req.path.exclude?('uploads')
    }
  end
end
