# frozen_string_literal: true

module EncodedIds
  # UuidIdentifiable for models with UUID primary keys using base62 encoding
  #
  # Since UUIDs are already non-sequential and random, this focuses on:
  # 1. Adding a type prefix for easy identification
  # 2. Shortening the ID for better URL/API ergonomics
  # 3. Maintaining bi-directional conversion (public_id <-> UUID)
  #
  # Usage:
  #   class User < ApplicationRecord
  #     include EncodedIds::UuidIdentifiable
  #     set_public_id_prefix "usr"
  #   end
  #
  #   user.public_id          # => "usr_4k8xJm2pN9qW"
  #   User.find_by_public_id("usr_4k8xJm2pN9qW")  # => User instance
  #
  module UuidIdentifiable
    extend ActiveSupport::Concern

    UUID_FORMAT = /\A\h{8}-\h{4}-\h{4}-\h{4}-\h{12}\z/
    MAX_UUID = (1 << 128) - 1

    included do
      class_attribute :public_id_prefix, default: nil
      class_attribute :use_prefix_in_routes, default: nil
      EncodedIds::Finder.install(self)
    end

    # Returns the full public ID with prefix
    def public_id
      encoded = encoded_id
      encoded && "#{self.class.get_public_id_prefix}#{separator}#{encoded}"
    end

    # Returns just the encoded UUID (without prefix) for use in URLs
    def encoded_id
      self.class.encode_uuid(id)
    end

    # Override to_param for Rails URL generation
    # Respects use_prefix_in_routes configuration
    def to_param
      EncodedIds.use_prefix_in_routes?(self.class) ? public_id : encoded_id
    end

    def separator
      EncodedIds.configuration.separator
    end

    # Alias for Rails conventions
    alias_method :to_public_param, :public_id

    class_methods do
      # Set the prefix for this model's public IDs
      def set_public_id_prefix(prefix, use_prefix_in_routes: nil)
        self.public_id_prefix = prefix.to_s.freeze
        self.use_prefix_in_routes = use_prefix_in_routes
      end

      # Get the configured prefix, with validation
      def get_public_id_prefix
        configured_public_id_prefix ||
          raise(MissingPrefixError, "Public ID prefix not set for #{name}. Call set_public_id_prefix in your model.")
      end

      def configured_public_id_prefix
        public_id_prefix.presence
      end

      # Find a record by its public ID
      def find_by_public_id(public_id)
        uuid = uuid_from_public_id(public_id)
        uuid && find_by(primary_key => uuid)
      end

      # Find a record by its public ID, raising RecordNotFound if not found
      def find_by_public_id!(public_id)
        find_by_public_id(public_id) || EncodedIds.not_found!(self, public_id)
      end

      # True when +public_id+ has this model's prefix and an encoded UUID that decodes.
      def valid_public_id?(public_id)
        !uuid_from_public_id(public_id).nil?
      end

      # Used by EncodedIds::Finder: the primary key for a string given to find.
      # A UUID is checked first, so a prefix that looks like hex cannot capture it.
      def encoded_ids_lookup_id(value)
        return value.downcase if UUID_FORMAT.match?(value)

        encoded = EncodedIds.strip_prefix(value, configured_public_id_prefix) || value
        decode_to_uuid(encoded) || EncodedIds.not_found!(self, value)
      end

      # Encode a UUID to a shorter base62 string
      def encode_uuid(uuid)
        return nil if uuid.blank?

        Base62.encode(uuid.to_s.delete("-").to_i(16), EncodedIds.configuration.base62_alphabet)
      end

      # Decode a base62 string back to UUID format. Returns nil for anything
      # encode_uuid cannot produce: unknown characters, leading zero digits,
      # values over 128 bits.
      def decode_to_uuid(encoded)
        return nil unless encoded.is_a?(String) && !encoded.empty?

        alphabet = EncodedIds.configuration.base62_alphabet
        return nil if encoded.length > max_encoded_length(alphabet)
        return nil if encoded.length > 1 && encoded.start_with?(alphabet[0])

        number = Base62.decode(encoded, alphabet)
        return nil if number.nil? || number > MAX_UUID

        hex = number.to_s(16).rjust(32, "0")
        "#{hex[0, 8]}-#{hex[8, 4]}-#{hex[12, 4]}-#{hex[16, 4]}-#{hex[20, 12]}"
      end

      private

      def uuid_from_public_id(public_id)
        return nil unless public_id.is_a?(String)

        encoded = EncodedIds.strip_prefix(public_id, configured_public_id_prefix)
        encoded && decode_to_uuid(encoded)
      end

      def max_encoded_length(alphabet)
        (128 / Math.log2(alphabet.length)).ceil
      end
    end
  end
end
