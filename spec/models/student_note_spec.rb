# frozen_string_literal: true

require 'rails_helper'

RSpec.describe StudentNote do
  it 'requires content within the limit' do
    note = build(:student_note, content: 'a' * (StudentNote::MAX_CONTENT_LENGTH + 1))

    expect(note).not_to be_valid
    expect(note.errors[:content]).to be_present
  end

  it 'maps to profile payload' do
    note = create(:student_note, content: 'Ready for B2 writing.')

    payload = note.as_profile

    expect(payload[:body]).to eq('Ready for B2 writing.')
    expect(payload[:author]).to eq(note.author.full_name)
    expect(payload[:createdAt]).to be_present
  end
end
