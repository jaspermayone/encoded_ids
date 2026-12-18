# frozen_string_literal: true

require "spec_helper"

RSpec.describe EncodedIds::HashidIdentifiable do
  let!(:user) { User.create! }

  describe "compatibility with hashid-rails 1.x" do
    # Made with hashid-rails 1.4.1: salt "test-salt", min length 8, default alphabet, table "users".
    it "produces the same hashes" do
      expect([1, 2, 1000, 2**40].map { |id| User.encode_id(id) })
        .to eq(%w[d14m7c01 jwvrgcv1 1yjrcov7 jqkcr40xk4r7q])
    end

    it "decodes hashes made by hashid-rails" do
      expect(User.decode_id("1yjrcov7")).to eq(1000)
    end
  end

  describe "#public_id" do
    it "joins the prefix and the hashid" do
      expect(user.public_id).to eq("usr_#{user.hashid}")
    end

    it "joins prefix segments" do
      phone = PhoneNumber.create!
      expect(phone.public_id).to eq("int_phn_#{phone.hashid}")
    end

    it "is nil for an unsaved record" do
      expect(User.new.public_id).to be_nil
    end

    it "uses the configured separator" do
      EncodedIds.configuration.separator = "-"
      expect(user.public_id).to eq("usr-#{user.hashid}")
    end
  end

  describe "#to_param" do
    it "returns the hashid by default" do
      expect(user.to_param).to eq(user.hashid)
    end

    it "returns the public_id when the global setting is on" do
      EncodedIds.configuration.use_prefix_in_routes = true
      expect(user.to_param).to eq(user.public_id)
    end

    it "returns the public_id when the model setting is on" do
      document = Document.create!
      expect(document.to_param).to eq(document.public_id)
    end
  end

  describe "settings" do
    it "uses the global min length when the model sets none" do
      EncodedIds.configuration.hashid_min_length = 16
      expect(user.hashid.length).to be >= 16
    end

    it "uses the model min length over the global one" do
      expect(Document.create!.hashid.length).to be >= 12
    end

    it "uses the model salt" do
      document = Document.create!
      expected = Hashids.new("documentsdocument-salt", 12, EncodedIds.configuration.hashid_alphabet).encode(42, document.id)
      expect(document.hashid).to eq(expected)
    end

    it "sees a global salt that changes after the model is loaded" do
      before = user.hashid
      EncodedIds.configuration.hashid_salt = "another-salt"
      expect(user.hashid).not_to eq(before)
    end
  end

  describe ".find" do
    it "finds by integer ID" do
      expect(User.find(user.id)).to eq(user)
    end

    it "finds by hashid" do
      expect(User.find(user.hashid)).to eq(user)
    end

    it "finds by public_id" do
      expect(User.find(user.public_id)).to eq(user)
    end

    it "finds several records by hashid" do
      other = User.create!
      expect(User.find([user.hashid, other.public_id])).to contain_exactly(user, other)
    end

    it "rejects a raw integer ID in a string by default" do
      expect { User.find(user.id.to_s) }.to raise_error(ActiveRecord::RecordNotFound)
    end

    it "accepts a raw integer ID in a string when allowed" do
      EncodedIds.configuration.allow_raw_ids = true
      expect(User.find(user.id.to_s)).to eq(user)
    end

    it "rejects a public_id with another prefix" do
      expect { User.find("doc_#{user.hashid}") }.to raise_error(ActiveRecord::RecordNotFound)
    end

    it "rejects a prefix with a hash that does not decode" do
      expect { User.find("usr_nothash") }.to raise_error(ActiveRecord::RecordNotFound)
    end

    it "keeps the scope of a relation" do
      inactive = User.create!(active: false)
      expect { User.where(active: true).find(inactive.public_id) }.to raise_error(ActiveRecord::RecordNotFound)
      expect(User.where(active: true).find(user.public_id)).to eq(user)
    end

    it "works through an association" do
      account = Account.create!
      member = account.users.create!
      expect(account.users.find(member.public_id)).to eq(member)
      expect { account.users.find(user.public_id) }.to raise_error(ActiveRecord::RecordNotFound)
    end

    it "works through a loaded association with inverse_of" do
      account = Account.create!
      member = account.users.create!
      account.users.load
      expect(account.users.find(member.public_id)).to eq(member)
      expect(account.users.find(member.hashid)).to eq(member)
      expect { account.users.find(member.id.to_s) }.to raise_error(ActiveRecord::RecordNotFound)
    end

    it "accepts raw IDs inside EncodedIds.with_raw_ids" do
      expect(EncodedIds.with_raw_ids { User.find(user.id.to_s) }).to eq(user)
      expect { User.find(user.id.to_s) }.to raise_error(ActiveRecord::RecordNotFound)
    end

    it "restores the raw ID setting after an error in with_raw_ids" do
      expect { EncodedIds.with_raw_ids { raise "boom" } }.to raise_error("boom")
      expect(EncodedIds.raw_ids_allowed_here?).to be(false)
    end

    it "turns an allowed raw ID into an Integer" do
      EncodedIds.configuration.allow_raw_ids = true
      expect(User.encoded_ids_lookup_id("42")).to eq(42)
    end

    it "gives an STI subclass the same IDs as its parent" do
      admin = Admin.create!
      expect(User.find(admin.public_id)).to eq(admin)
      expect(Admin.find(admin.hashid)).to eq(admin)
      expect(Admin.where(active: true).find(admin.public_id)).to eq(admin)
    end
  end

  describe "GlobalID" do
    it "locates records, as ActiveJob and deliver_later do" do
      other = User.create!
      expect(GlobalID::Locator.locate(user.to_global_id)).to eq(user)
      expect(GlobalID::Locator.locate_many([user.to_global_id, other.to_global_id])).to eq([user, other])
      expect(GlobalID::Locator.locate_signed(user.to_signed_global_id)).to eq(user)
    end

    it "locates records through a custom block locator" do
      GlobalID::Locator.use(:"block-app") { |gid| gid.model_class.find(gid.model_id) }
      gid = GlobalID.create(user, app: "block-app")
      expect(GlobalID::Locator.locate(gid)).to eq(user)
    end
  end

  describe ".find_by_public_id" do
    it "finds the record" do
      expect(User.find_by_public_id(user.public_id)).to eq(user)
    end

    it "returns nil for bad input" do
      expect(User.find_by_public_id(nil)).to be_nil
      expect(User.find_by_public_id(user.hashid)).to be_nil
      expect(User.find_by_public_id("usr_")).to be_nil
      expect(User.find_by_public_id("usr_nothash")).to be_nil
    end

    it "raises with the bang version" do
      expect { User.find_by_public_id!("usr_nothash") }.to raise_error(ActiveRecord::RecordNotFound)
    end

    it "keeps the scope of a relation" do
      inactive = User.create!(active: false)
      expect(User.where(active: true).find_by_public_id(inactive.public_id)).to be_nil
      expect(User.where(active: true).find_by_hashid(inactive.hashid)).to be_nil
      expect(User.where(active: true).find_by_public_id(user.public_id)).to eq(user)
    end
  end

  describe ".valid_public_id?" do
    it "checks the prefix and the hash" do
      expect(User.valid_public_id?(user.public_id)).to be(true)
      expect(User.valid_public_id?("usr_nothash")).to be(false)
      expect(User.valid_public_id?(user.hashid)).to be(false)
    end
  end

  describe ".get_public_id_prefix" do
    it "raises when no prefix is set" do
      model = Class.new(ActiveRecord::Base) do
        self.table_name = "users"
        include EncodedIds::HashidIdentifiable
      end
      expect { model.get_public_id_prefix }.to raise_error(EncodedIds::MissingPrefixError)
    end
  end
end
