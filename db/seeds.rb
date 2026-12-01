# frozen_string_literal: true

Currency.where(default: true).where.not(code: 'UAH').update_all(default: false)

Currency.find_or_initialize_by(code: 'UAH').tap do |currency|
  currency.name = 'Ukrainian hryvnia'
  currency.symbol = '₴'
  currency.subunit_to_unit = 100
  currency.active = true
  currency[:default] = true
  currency.save!
end

if ActiveModel::Type::Boolean.new.cast(ENV['SEED_DEMO'])
  Demo::Seeder.call
  puts 'Demo workspace ready: ava.thompson@example.com / DemoPass123'
else
  puts 'Demo workspace skipped (set SEED_DEMO=1 to seed demo teachers and students).'
end

platform_admin_email = ENV.fetch('PLATFORM_ADMIN_EMAIL', 'admin@gmail.com')
platform_admin_password = ENV.fetch('PLATFORM_ADMIN_PASSWORD', 'admin@gmail.com')

AdminUser.find_or_create_by!(email: platform_admin_email) do |admin_user|
  admin_user.password = platform_admin_password
  admin_user.password_confirmation = platform_admin_password
end

puts "Platform admin ready: #{platform_admin_email} (Active Admin / Sidekiq at /admin)"