# frozen_string_literal: true

ActiveAdmin.register Workspace do
  menu priority: 1
  includes :owner

  permit_params :name, :workspace_type, :owner_id

  index do
    selectable_column
    id_column
    column :name do |workspace|
      AdminDisplayValue.for(workspace, :name)
    end
    column :workspace_type do |workspace|
      AdminDisplayValue.for(workspace, :workspace_type)
    end
    column :owner do |workspace|
      AdminDisplayValue.for(workspace, :owner)
    end
    column :created_at do |workspace|
      AdminDisplayValue.for(workspace, :created_at)
    end
    actions
  end

  filter :name
  filter :workspace_type, as: :select, collection: Workspace.workspace_types
  filter :owner
  filter :created_at

  show do
    attributes_table do
      %i[id name workspace_type owner created_at updated_at].each do |name|
        row name do |record|
          AdminDisplayValue.for(record, name)
        end
      end
    end

    panel User.model_name.human(count: 2) do
      table_for workspace.users do
        column :id
        column :email
        column :full_name
        column :role do |user|
          AdminDisplayValue.for(user, :role)
        end
      end
    end
  end

  form do |f|
    f.inputs do
      f.input :name
      f.input :workspace_type,
              as: :select,
              collection: AdminFormInput.enum_collection(Workspace, :workspace_type),
              include_blank: false
      f.input :owner
    end
    f.actions
  end
end
