# frozen_string_literal: true

require "spec_helper"

RSpec.describe EncodedIds do
  it "has a version number" do
    expect(EncodedIds::VERSION).not_to be_nil
  end

  describe ".configure" do
    it "yields the configuration" do
      expect { |b| described_class.configure(&b) }.to yield_with_args(EncodedIds::Configuration)
    end

    it "allows setting configuration values" do
      described_class.configure { |config| config.separator = "-" }

      expect(described_class.configuration.separator).to eq("-")
    end
  end

  describe EncodedIds::Configuration do
    subject(:config) { described_class.new }

    around do |example|
      saved = ENV.delete("HASHID_SALT")
      example.run
    ensure
      saved.nil? ? ENV.delete("HASHID_SALT") : ENV["HASHID_SALT"] = saved
    end

    it "uses an explicit salt first" do
      ENV["HASHID_SALT"] = "from-env"
      config.hashid_salt = "explicit"

      expect([config.resolved_hashid_salt, config.hashid_salt_source]).to eq(["explicit", :config])
    end

    it "falls back to ENV" do
      ENV["HASHID_SALT"] = "from-env"

      expect([config.resolved_hashid_salt, config.hashid_salt_source]).to eq(["from-env", :env])
    end

    it "resolves the salt again after a new salt is set" do
      ENV["HASHID_SALT"] = "from-env"
      config.resolved_hashid_salt
      config.hashid_salt = "later"

      expect(config.resolved_hashid_salt).to eq("later")
    end

    it "uses an empty salt when nothing is set, and does not keep it" do
      expect([config.resolved_hashid_salt, config.hashid_salt_source]).to eq(["", :none])
      ENV["HASHID_SALT"] = "set-later"
      expect(config.resolved_hashid_salt).to eq("set-later")
    end

    it "does not accept raw IDs by default" do
      expect(config.allow_raw_ids).to be(false)
    end
  end

  describe EncodedIds::Base62 do
    let(:alphabet) { EncodedIds::Configuration.new.base62_alphabet }

    it "round-trips integers" do
      [0, 1, 61, 62, 2**128 - 1].each do |number|
        expect(described_class.decode(described_class.encode(number, alphabet), alphabet)).to eq(number)
      end
    end

    it "returns nil for characters outside the alphabet" do
      expect(described_class.decode("ab-c", alphabet)).to be_nil
    end
  end
end
