# frozen_string_literal: true

# Create admin user from environment variables on startup
# Set ADMIN_EMAIL and ADMIN_PASSWORD in .env to auto-create an admin account

Rails.application.config.after_initialize do
  next unless defined?(User) && User.table_exists?

  admin_email = ENV['ADMIN_EMAIL']
  admin_password = ENV['ADMIN_PASSWORD']

  if admin_email.present? && admin_password.present?
    User.find_or_create_by!(email: admin_email) do |user|
      user.name = 'Admin'
      user.password = admin_password
      user.password_confirmation = admin_password
      user.role = :admin
      user.preferences = {
        'default_model' => ModelsConfig.default_actor_model,
        'default_director_model' => ModelsConfig.default_director_model,
        'default_chat_type' => 'director',
        'onboarding_completed' => true # Admin skips onboarding
      }
      Rails.logger.info "[AdminUser] Created admin user: #{admin_email}"
    end.tap do |user|
      # Ensure user is admin even if already existed
      user.update!(role: :admin) unless user.admin?
    end
  end
rescue StandardError => e
  Rails.logger.warn "[AdminUser] Failed to create admin user: #{e.message}"
end
