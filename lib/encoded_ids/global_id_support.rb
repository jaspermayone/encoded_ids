# frozen_string_literal: true

module EncodedIds
  # GlobalID (ActiveJob arguments, deliver_later, Turbo broadcasts) stores the raw primary key
  # and passes it to find as a string. Allow raw IDs for those lookups only.
  module GlobalIdSupport
    def self.install
      return unless defined?(::GlobalID::Locator::BaseLocator)

      base = ::GlobalID::Locator::BaseLocator
      base.prepend(self) unless base <= self
    end

    def locate(gid, options = {})
      EncodedIds.with_raw_ids { super }
    end

    def locate_many(gids, options = {})
      EncodedIds.with_raw_ids { super }
    end
  end
end
