# frozen_string_literal: true

module EncodedIds
  class Configuration
    # Hashid configuration
    attr_accessor :hashid_min_length, :hashid_alphabet

    # The salt set explicitly with +hashid_salt=+. Use +resolved_hashid_salt+ for the salt in use.
    attr_reader :hashid_salt

    # Base62 alphabet for UUID encoding
    attr_accessor :base62_alphabet

    # Separator between prefix and hash
    attr_accessor :separator

    # Whether to include the prefix in to_param URLs
    # true = /users/usr_k5qx9z (Stripe style)
    # false = /users/k5qx9z (cleaner)
    attr_accessor :use_prefix_in_routes

    # Whether find accepts a raw integer primary key given as a string ("123").
    # false (default) stops enumeration of records through params.
    # Integer arguments (User.find(123)) always work.
    attr_accessor :allow_raw_ids

    def initialize
      @hashid_salt = nil
      @hashid_min_length = 8
      @hashid_alphabet = "abcdefghijklmnopqrstuvwxyz0123456789"
      @base62_alphabet = "0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz"
      @separator = "_"
      @use_prefix_in_routes = false
      @allow_raw_ids = false
    end

    def hashid_salt=(value)
      @hashid_salt = value
      @resolved_hashid_salt = nil
    end

    # The salt in use, resolved on first use so that it sees values from config/initializers:
    # 1. hashid_salt set with EncodedIds.configure
    # 2. Rails credentials hashid.salt
    # 3. ENV["HASHID_SALT"]
    # 4. Rails secret_key_base (not recommended)
    def resolved_hashid_salt
      return @resolved_hashid_salt if @resolved_hashid_salt

      salt, @hashid_salt_source = hashid_salt_with_source
      salt = salt.to_s.dup.freeze
      # Do not keep the empty fallback: credentials or the app may not be loaded yet.
      @resolved_hashid_salt = salt unless @hashid_salt_source == :none
      salt
    end

    # :config, :credentials, :env, :secret_key_base or :none
    def hashid_salt_source
      resolved_hashid_salt
      @hashid_salt_source
    end

    private

    def hashid_salt_with_source
      return [@hashid_salt, :config] unless @hashid_salt.nil?

      app = (defined?(::Rails) && ::Rails.respond_to?(:application)) ? ::Rails.application : nil
      credentials_salt = app&.credentials&.dig(:hashid, :salt)
      return [credentials_salt, :credentials] if credentials_salt
      return [ENV["HASHID_SALT"], :env] if ENV["HASHID_SALT"]
      return [app.secret_key_base, :secret_key_base] if app&.secret_key_base

      ["", :none]
    end
  end
end
