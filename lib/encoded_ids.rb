# frozen_string_literal: true

require "active_support"
require "active_support/core_ext/object/blank"
require "active_record"
require "hashids"
require_relative "encoded_ids/version"
require_relative "encoded_ids/configuration"
require_relative "encoded_ids/base62"
require_relative "encoded_ids/finder"
require_relative "encoded_ids/hashid_identifiable"
require_relative "encoded_ids/uuid_identifiable"
require_relative "encoded_ids/controller_helpers"
require_relative "encoded_ids/global_id_support"
require_relative "encoded_ids/railtie" if defined?(Rails::Railtie)

EncodedIds::GlobalIdSupport.install

module EncodedIds
  class Error < StandardError; end

  # Raised when a model uses a public ID before it sets a prefix.
  class MissingPrefixError < Error; end

  class << self
    attr_writer :configuration

    def configuration
      @configuration ||= Configuration.new
    end

    def configure
      yield(configuration)
    end

    def reset_configuration!
      @configuration = Configuration.new
    end

    # Accept raw ID strings in find for the duration of the block, whatever allow_raw_ids says.
    # Used for GlobalID lookups (ActiveJob, deliver_later, Turbo), which pass "123" to find.
    def with_raw_ids
      state = ActiveSupport::IsolatedExecutionState
      previous = state[:encoded_ids_raw_ids]
      state[:encoded_ids_raw_ids] = true
      yield
    ensure
      state[:encoded_ids_raw_ids] = previous
    end

    def raw_ids_allowed_here?
      ActiveSupport::IsolatedExecutionState[:encoded_ids_raw_ids] == true
    end

    # Per-model setting wins; nil falls back to the global setting.
    def use_prefix_in_routes?(model)
      model.use_prefix_in_routes.nil? ? configuration.use_prefix_in_routes : model.use_prefix_in_routes
    end

    # Returns the part after "<prefix><separator>", or nil when +value+ does not start with it.
    def strip_prefix(value, prefix)
      return nil if prefix.nil?

      head = "#{prefix}#{configuration.separator}"
      return nil unless value.start_with?(head)

      value[head.length..].presence
    end

    def not_found!(model, value)
      raise ActiveRecord::RecordNotFound.new(
        "Couldn't find #{model.name} with '#{model.primary_key}'=#{value.inspect}",
        model.name, model.primary_key, value
      )
    end
  end
end
