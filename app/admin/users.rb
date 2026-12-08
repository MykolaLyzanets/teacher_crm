# frozen_string_literal: true

ActiveAdmin.register User do
  menu priority: 2
  includes :workspace

  permit_params :full_name, :email, :role, :workspace_id

  index do
    selectable_column
    id_column
    column :email do |user|
      AdminDisplayValue.for(user, :email)
    end
    column :full_name do |user|
      AdminDisplayValue.for(user, :full_name)
    end
    column :role do |user|
      AdminDisplayValue.for(user, :role)
    end
    column :workspace do |user|
      AdminDisplayValue.for(user, :workspace)
    end
    column :created_at do |user|
      AdminDisplayValue.for(user, :created_at)
    end
    actions
  end

  filter :email
  filter :full_name
  filter :role, as: :select, collection: User.roles
  filter :workspace
  filter :created_at

  show do
    attributes_table do
      %i[id email full_name role workspace provider uid created_at updated_at].each do |name|
        row name do |user|
          AdminDisplayValue.for(user, name)
        end
      end
    end
  end

  form do |f|
    f.inputs do
      f.input :email
      f.input :full_name
      f.input :role,
              as: :select,
              collection: AdminFormInput.enum_collection(User, :role),
              include_blank: false
      f.input :workspace
    end
    f.actions
  end
end
