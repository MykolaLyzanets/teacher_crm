# frozen_string_literal: true

module AdminFormInput
  module_function

  def enum_collection(model, attr)
    i18n_key = model.model_name.i18n_key
    model.defined_enums[attr.to_s].keys.map do |enum_key|
      label = I18n.t("activerecord.enums.#{i18n_key}.#{attr}.#{enum_key}", default: enum_key.to_s.humanize)
      [label, enum_key]
    end
  end

  def column_allows_blank?(col)
    col.nil? || col.null
  end

  def apply(form, model, name)
    col = model.columns_hash[name.to_s]
    foreign_key_assoc = model.reflect_on_all_associations.find { |reflection| reflection.foreign_key.to_s == name.to_s }

    if foreign_key_assoc
      collection = foreign_key_assoc.klass.order(:id).limit(500)
      form.input name,
                 as: :select,
                 collection: collection,
                 include_blank: column_allows_blank?(col)
      return
    end

    if col.nil?
      form.input name
      return
    end

    if model.defined_enums.key?(name.to_s)
      form.input name,
                 as: :select,
                 collection: enum_collection(model, name),
                 include_blank: column_allows_blank?(col)
      return
    end

    case col.type
    when :text
      form.input name, as: :text
    when :date
      form.input name, as: :date_select
    when :datetime, :time, :timestamptz
      form.input name, as: :datetime_select
    when :boolean
      form.input name
    when :json, :jsonb
      value = form.object.public_send(name)
      form.input name, as: :text, input_html: { value: value.is_a?(String) ? value : value.to_json }
    else
      if col.sql_type.to_s.include?('timestamp')
        form.input name, as: :datetime_select
      else
        form.input name
      end
    end
  end
end