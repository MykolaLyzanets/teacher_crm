# frozen_string_literal: true

require 'rails_helper'

RSpec.describe LessonsHelper, type: :helper do
  let(:zone) { Time.find_zone('Europe/Kyiv') }

  def lesson_payload(starts_at:, ends_at:, status: 'confirmed', with_iso: true)
    local_start = starts_at.in_time_zone(zone)
    local_end = ends_at.in_time_zone(zone)
    payload = {
      status:,
      date: local_start.to_date.iso8601,
      startTime: local_start.strftime('%H:%M'),
      endTime: local_end.strftime('%H:%M'),
      timezone: zone.tzinfo.name
    }
    return payload if !with_iso

    payload.merge(startsAt: starts_at.iso8601, endsAt: ends_at.iso8601)
  end

  describe '#lesson_review_status' do
    it 'marks a started lesson as in progress until it ends' do
      lesson = lesson_payload(starts_at: zone.now - 10.minutes, ends_at: zone.now + 50.minutes)

      expect(helper.lesson_review_status(lesson)).to eq('in_progress')
      expect(helper.lesson_upcoming?(lesson)).to eq(false)
      expect(helper.lesson_needs_outcome?(lesson)).to eq(true)
    end

    it 'keeps future lessons as upcoming' do
      lesson = lesson_payload(starts_at: zone.now + 1.hour, ends_at: zone.now + 2.hours)

      expect(helper.lesson_review_status(lesson)).to eq('upcoming')
      expect(helper.lesson_upcoming?(lesson)).to eq(true)
      expect(helper.lesson_needs_outcome?(lesson)).to eq(false)
    end

    it 'requires an outcome after the lesson ends' do
      lesson = lesson_payload(starts_at: zone.now - 2.hours, ends_at: zone.now - 1.hour)

      expect(helper.lesson_review_status(lesson)).to eq('outcome_required')
      expect(helper.lesson_needs_outcome?(lesson)).to eq(true)
    end

    it 'detects in-progress lessons from date and clock fields when iso timestamps are missing' do
      lesson = lesson_payload(
        starts_at: zone.now - 10.minutes,
        ends_at: zone.now + 50.minutes,
        with_iso: false
      )

      expect(helper.lesson_started?(lesson)).to eq(true)
      expect(helper.lesson_ended?(lesson)).to eq(false)
      expect(helper.lesson_review_status(lesson)).to eq('in_progress')
    end
  end

  describe '#format_lesson_activity_time' do
    it 'formats UTC timestamps in Europe/Kyiv' do
      utc = Time.utc(2026, 12, 8, 18, 13, 0)

      expect(helper.format_lesson_activity_time(utc)).to include('20:13')
    end
  end
end
