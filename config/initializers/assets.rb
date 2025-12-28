# frozen_string_literal: true

# Add app/assets/builds to the asset load path for Tailwind CSS
Rails.application.config.assets.paths << Rails.root.join('app/assets/builds')
