# frozen_string_literal: true

require "spec_helper"

RSpec.describe EncodedIds::UuidIdentifiable do
  let!(:org) { Organization.create! }

  describe "encoding" do
    # Made with the 1.x encoder.
    it "keeps the 1.x output" do
      expect(Organization.encode_uuid("9f1c2b7e-3d4a-4e5f-8a6b-7c8d9e0f1a2b")).to eq("4qEeWhb1gWfOTW3ErGMHkJ")
      expect(Organization.encode_uuid("ffffffff-ffff-ffff-ffff-ffffffffffff")).to eq("7n42DGM5Tflk9n8mt7Fhc7")
      expect(Organization.encode_uuid("00000000-0000-0000-0000-000000000001")).to eq("1")
    end

    it "round-trips" do
      expect(Organization.decode_to_uuid(org.encoded_id)).to eq(org.id)
    end

    it "rejects input that encode_uuid cannot produce" do
      expect(Organization.decode_to_uuid("abc-def")).to be_nil
      expect(Organization.decode_to_uuid("01")).to be_nil
      expect(Organization.decode_to_uuid("z" * 23)).to be_nil
      expect(Organization.decode_to_uuid("zzzzzzzzzzzzzzzzzzzzzz")).to be_nil
    end
  end

  describe "#public_id" do
    it "joins the prefix and the encoded UUID" do
      expect(org.public_id).to eq("org_#{org.encoded_id}")
    end

    it "is nil for an unsaved record" do
      expect(Organization.new.public_id).to be_nil
    end
  end

  describe ".find" do
    it "finds by UUID, encoded UUID and public_id" do
      expect(Organization.find(org.id)).to eq(org)
      expect(Organization.find(org.encoded_id)).to eq(org)
      expect(Organization.find(org.public_id)).to eq(org)
    end

    it "raises RecordNotFound for an encoded UUID with no record" do
      missing = Organization.encode_uuid(SecureRandom.uuid)
      expect { Organization.find(missing) }.to raise_error(ActiveRecord::RecordNotFound)
    end

    it "raises RecordNotFound for input that does not decode" do
      expect { Organization.find("not-valid!") }.to raise_error(ActiveRecord::RecordNotFound)
    end

    it "finds a raw UUID when the separator is a hyphen" do
      EncodedIds.configuration.separator = "-"
      expect(Organization.find(org.id)).to eq(org)
      expect(Organization.find(org.public_id)).to eq(org)
    end

    it "works through an association" do
      account = Account.create!
      member = account.organizations.create!
      expect(account.organizations.find(member.public_id)).to eq(member)
      expect { account.organizations.find(org.public_id) }.to raise_error(ActiveRecord::RecordNotFound)
      account.organizations.load
      expect(account.organizations.find(member.encoded_id)).to eq(member)
    end

    it "locates records through GlobalID" do
      expect(GlobalID::Locator.locate(org.to_global_id)).to eq(org)
    end
  end

  describe ".find_by_public_id" do
    it "finds the record or returns nil" do
      expect(Organization.find_by_public_id(org.public_id)).to eq(org)
      expect(Organization.find_by_public_id(org.encoded_id)).to be_nil
      expect(Organization.find_by_public_id("usr_#{org.encoded_id}")).to be_nil
    end
  end
end
