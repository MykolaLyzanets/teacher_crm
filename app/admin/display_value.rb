# frozen_string_literal: true

module AdminDisplayValue
  module_function

  def for(record, attr)
    value = record.public_send(attr)
    return '—' if value.nil? || (value.respond_to?(:empty?) && value.empty? && !value.is_a?(Numeric))

    if value.is_a?(ApplicationRecord)
      return record_label(value)
    end

    if record.class.defined_enums.key?(attr.to_s)
      return enum_label(record, attr, value)
    end

    if value.is_a?(TrueClass) || value.is_a?(FalseClass)
      return I18n.t(value ? 'active_admin.status_tag.yes' : 'active_admin.status_tag.no')
    end

    if value.is_a?(Time) || value.is_a?(Date) || value.is_a?(DateTime) || value.is_a?(ActiveSupport::TimeWithZone)
      return I18n.l(value)
    end

    if value.is_a?(Hash) || value.is_a?(Array)
      return value.to_json
    end

    if attr.to_s.end_with?('_id') && value.is_a?(Integer)
      reflection = association_for_foreign_key(record.class, attr.to_s)
      if reflection
        associated = record.association(reflection.name).reader
        associated ||= reflection.klass.find_by(id: value)
        return record_label(associated) if associated.present?
      end
    end

    value
  rescue StandardError
    value
  end

  def enum_label(record, attr, value)
    key = record.model_name.i18n_key
    I18n.t("activerecord.enums.#{key}.#{attr}.#{value}", default: value.to_s.humanize)
  end

  def record_label(record)
    return '—' if record.nil?

    if record.respond_to?(:display_label)
      label = record.display_label
      return label if label.present?
    end

    if record.respond_to?(:full_name) && record.full_name.present?
      return record.full_name
    end

    if record.respond_to?(:display_name) && record.display_name.present?
      return record.display_name
    end

    if record.respond_to?(:name) && record.name.present?
      return record.name
    end

    if record.respond_to?(:email) && record.email.present?
      return record.email
    end

    if record.respond_to?(:title) && record.title.present?
      return record.title
    end

    "##{record.id}"
  end

  def association_for_foreign_key(model, foreign_key)
    model.reflect_on_all_associations.find { |reflection| reflection.foreign_key.to_s == foreign_key }
  end
end