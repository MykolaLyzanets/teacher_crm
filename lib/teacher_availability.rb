# frozen_string_literal: true

module TeacherAvailability
  WEEK_DAYS = %w[Monday Tuesday Wednesday Thursday Friday Saturday Sunday].freeze

  module_function

  def parse_slots(raw)
    data = raw.is_a?(String) ? JSON.parse(raw) : raw
    return [] unless data.is_a?(Array)

    data.filter_map do |row|
      next if row.blank?

      h = row.with_indifferent_access
      lesson_type_id = h[:lessonTypeId].to_s.presence || 'any'
      {
        'id' => h[:id].to_s.presence || "slot-#{SecureRandom.hex(4)}",
        'day' => h[:day].to_s,
        'startTime' => h[:startTime].to_s,
        'endTime' => h[:endTime].to_s,
        'lessonType' => 'any',
        'lessonTypeId' => lesson_type_id,
        'format' => h[:format].to_s.presence || 'any'
      }
    end
  rescue JSON::ParserError
    []
  end

  def slots_for_form(profile)
    sort_slots(Array(profile.availability_slots))
  end

  def sort_slots(slots)
    slots.sort_by do |slot|
      [WEEK_DAYS.index(slot['day']) || 99, minutes_of(slot['startTime']), minutes_of(slot['endTime'])]
    end
  end

  def minutes_of(time)
    h, m = time.to_s.split(':').map(&:to_i)
    (h || 0) * 60 + (m || 0)
  end

  def timeline_bounds(slots)
    start_min = 8 * 60
    end_min = 20 * 60
    Array(slots).each do |row|
      slot = row.with_indifferent_access
      start_t = minutes_of(slot[:startTime])
      end_t = minutes_of(slot[:endTime])
      next if end_t <= start_t

      start_min = [start_min, (start_t / 60) * 60].min
      end_min = [end_min, ((end_t + 59) / 60) * 60].max
    end
    { 'start' => start_min, 'end' => end_min }
  end

  def total_slot_minutes(slots)
    Array(slots).sum do |row|
      slot = row.with_indifferent_access
      start_t = minutes_of(slot[:startTime])
      end_t = minutes_of(slot[:endTime])
      [end_t - start_t, 0].max
    end
  end

end
