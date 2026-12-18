# frozen_string_literal: true

module EncodedIds
  # GlobalID (ActiveJob arguments, deliver_later, Turbo broadcasts) stores the raw primary key
  # and passes it to find as a string. Allow raw IDs for those lookups only.
  #
  # The wrapper sits on GlobalID::Locator.locate and .locate_many, which every locator
  # (built-in, block or custom class) and the signed lookups go through.
  #
  # The Railtie installs it. Without Rails, call EncodedIds::GlobalIdSupport.install
  # after globalid is loaded.
  module GlobalIdSupport
    def self.install
      return unless defined?(::GlobalID::Locator)

      target = ::GlobalID::Locator.singleton_class
      target.prepend(self) unless target <= self
    end

    def locate(*args, &block)
      EncodedIds.with_raw_ids { super(*args, &block) }
    end

    def locate_many(*args, &block)
      EncodedIds.with_raw_ids { super(*args, &block) }
    end
  end
end
