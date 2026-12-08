# frozen_string_literal: true

require 'database_cleaner/active_record'

RSpec.configure do |config|
  config.use_transactional_fixtures = false

  config.before(:suite) do
    DatabaseCleaner.clean_with(:truncation)
  end

  config.around(:each) do |example|
    strategy =
      if example.metadata[:type] == :feature || example.metadata[:js]
        :truncation
      else
        :transaction
      end

    DatabaseCleaner.strategy = strategy
    DatabaseCleaner.cleaning { example.run }
  end
end
