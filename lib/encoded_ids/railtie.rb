# frozen_string_literal: true

require "securerandom"

module EncodedIds
  class Railtie < ::Rails::Railtie
    # Runs after config/initializers, so it sees the salt set in EncodedIds.configure.
    # The salt itself is resolved on first use; see Configuration#resolved_hashid_salt.
    # Do not use an initializer with `after: :load_config_initializers`: that makes every
    # engine's config/initializers run before later railties, which breaks apps that
    # insert middleware relative to a gem's middleware.
    config.after_initialize do
      if Rails.env.development? && %i[secret_key_base none].include?(EncodedIds.configuration.hashid_salt_source)
        Rails.logger&.warn <<~WARNING
          [EncodedIds] No hashid_salt configured. Using secret_key_base as fallback.

          For better security, set a unique salt in config/credentials.yml.enc:
            hashid:
              salt: #{SecureRandom.hex(32)}

          Or via environment variable:
            HASHID_SALT=#{SecureRandom.hex(32)}

          Or in config/initializers/encoded_ids.rb:
            EncodedIds.configure do |config|
              config.hashid_salt = Rails.application.credentials.dig(:hashid, :salt) || ENV["HASHID_SALT"]
            end

          Using the default salt makes hash IDs predictable if someone knows your model IDs.
        WARNING
      end
    end

    config.after_initialize do
      EncodedIds::GlobalIdSupport.install
    end

    initializer "encoded_ids.include_controller_helpers" do
      ActiveSupport.on_load(:action_controller) do
        include EncodedIds::ControllerHelpers
      end
    end
  end
end
