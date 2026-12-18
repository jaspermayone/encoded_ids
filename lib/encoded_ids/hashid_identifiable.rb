# frozen_string_literal: true

module EncodedIds
  # HashidIdentifiable for models with integer primary keys using hashids
  #
  # Usage:
  #   class User < ApplicationRecord
  #     include EncodedIds::HashidIdentifiable
  #     set_public_id_prefix :usr
  #   end
  #
  #   user = User.first
  #   user.public_id        # => "usr_k5qx9z"
  #   User.find_by_public_id("usr_k5qx9z")  # => <User id: 1>
  #
  # Compositional prefixes:
  #   class Intel::Tool::PhoneNumber < ApplicationRecord
  #     include EncodedIds::HashidIdentifiable
  #     add_public_id_segment :int
  #     add_public_id_segment :tool
  #     add_public_id_segment :phn
  #   end
  #
  #   phone.public_id  # => "int_tool_phn_k5qx9z"
  #
  # The hashes are the same as those of hashid-rails 1.x with sign_hashids on
  # (salt "<table_name><salt>", signature 42), so IDs made before 2.0 still decode.
  module HashidIdentifiable
    extend ActiveSupport::Concern

    # The first number of every hash. It lets decode reject strings that are not our hashes.
    SIGNATURE = 42

    included do
      class_attribute :public_id_prefix
      class_attribute :public_id_segments, default: []
      class_attribute :hashid_min_length, default: nil
      class_attribute :use_prefix_in_routes, default: nil
      class_attribute :hashid_salt, default: nil, instance_accessor: false
      class_attribute :allow_raw_ids, default: nil, instance_accessor: false
      EncodedIds::Finder.install(self)
    end

    def hashid
      self.class.encode_id(id)
    end

    def public_id
      hash = hashid
      hash && "#{self.class.get_public_id_prefix}#{separator}#{hash}"
    end

    # Override to_param for Rails URL generation
    # Respects use_prefix_in_routes configuration
    def to_param
      EncodedIds.use_prefix_in_routes?(self.class) ? public_id : hashid
    end

    def separator
      EncodedIds.configuration.separator
    end

    class_methods do
      # Simple approach: set the full prefix directly
      # Options:
      #   - min_hash_length: Minimum length of the encoded hash (default: nil, uses global config)
      #   - use_prefix_in_routes: Include prefix in to_param URLs (default: nil, uses global config)
      #   - salt: Custom salt for this model (default: nil, uses global config)
      #   - allow_raw_ids: Accept "123" in find (default: nil, uses global config)
      def set_public_id_prefix(prefix, min_hash_length: nil, use_prefix_in_routes: nil, salt: nil, allow_raw_ids: nil)
        self.public_id_prefix = prefix.to_s.downcase
        self.hashid_min_length = min_hash_length
        self.use_prefix_in_routes = use_prefix_in_routes
        self.hashid_salt = salt
        self.allow_raw_ids = allow_raw_ids
      end

      # Compositional approach: add segments that get joined with the separator
      def add_public_id_segment(segment)
        self.public_id_segments = public_id_segments + [segment.to_s.downcase]
      end

      def get_public_id_prefix
        configured_public_id_prefix ||
          raise(MissingPrefixError, "#{name} includes EncodedIds::HashidIdentifiable, but no prefix has been set. Use set_public_id_prefix or add_public_id_segment.")
      end

      # The prefix, or nil when none is set. Segments take precedence.
      def configured_public_id_prefix
        return public_id_segments.join(EncodedIds.configuration.separator) if public_id_segments.present?

        public_id_prefix.presence
      end

      def encode_id(ids)
        ids.is_a?(Array) ? ids.map { |id| hashid_encode(id) } : hashid_encode(ids)
      end

      # fallback: true returns the input when it does not decode (hashid-rails compatible).
      def decode_id(ids, fallback: false)
        decode_one = ->(id) { hashid_decode(id) || (fallback ? id : nil) }
        ids.is_a?(Array) ? ids.map(&decode_one) : decode_one.call(ids)
      end

      def find_by_hashid(hashid)
        id = hashid_decode(hashid)
        id && find_by(primary_key => id)
      end

      def find_by_hashid!(hashid)
        find_by_hashid(hashid) || EncodedIds.not_found!(self, hashid)
      end

      def find_by_public_id(public_id)
        return nil unless public_id.is_a?(String)

        encoded = EncodedIds.strip_prefix(public_id, configured_public_id_prefix)
        encoded && find_by_hashid(encoded)
      end

      def find_by_public_id!(public_id)
        find_by_public_id(public_id) || EncodedIds.not_found!(self, public_id)
      end

      # True when +public_id+ has this model's prefix and a hash that decodes.
      def valid_public_id?(public_id)
        return false unless public_id.is_a?(String)

        encoded = EncodedIds.strip_prefix(public_id, configured_public_id_prefix)
        !encoded.nil? && !hashid_decode(encoded).nil?
      end

      def raw_ids_allowed?
        return true if EncodedIds.raw_ids_allowed_here?

        allow_raw_ids.nil? ? EncodedIds.configuration.allow_raw_ids : allow_raw_ids
      end

      # Used by EncodedIds::Finder: the primary key for a string given to find.
      def encoded_ids_lookup_id(value)
        if (encoded = EncodedIds.strip_prefix(value, configured_public_id_prefix))
          hashid_decode(encoded) || EncodedIds.not_found!(self, value)
        elsif (id = hashid_decode(value))
          id
        elsif raw_ids_allowed? && value.match?(/\A\d+\z/)
          # An Integer, so a second pass (class find, then relation find) cannot decode it as a hash.
          value.to_i
        else
          EncodedIds.not_found!(self, value)
        end
      end

      private

      def hashid_encode(id)
        return nil if id.nil?

        hashids.encode(SIGNATURE, id)
      end

      def hashid_decode(value)
        return nil unless value.is_a?(String) && !value.empty?

        numbers = hashids.decode(value)
        (numbers.size == 2 && numbers.first == SIGNATURE) ? numbers.last : nil
      rescue Hashids::InputError
        nil
      end

      # Hashids.new shuffles the alphabet, so build it once per class and settings.
      def hashids
        config = EncodedIds.configuration
        args = [
          "#{table_name}#{hashid_salt.nil? ? config.resolved_hashid_salt : hashid_salt}",
          hashid_min_length || config.hashid_min_length,
          config.hashid_alphabet
        ]
        cached = @encoded_ids_hashids
        return cached.last if cached && cached.first == args

        Hashids.new(*args).tap { |instance| @encoded_ids_hashids = [args, instance].freeze }
      end
    end
  end
end
