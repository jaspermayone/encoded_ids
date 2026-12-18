# frozen_string_literal: true

ActiveRecord::Base.establish_connection(adapter: "sqlite3", database: ":memory:")
ActiveRecord::Migration.verbose = false

ActiveRecord::Schema.define do
  create_table :accounts
  create_table :users do |t|
    t.references :account
    t.string :type
    t.boolean :active, default: true
  end
  create_table :documents
  create_table :phone_numbers
  create_table :organizations, id: :string do |t|
    t.references :account
  end
end

GlobalID.app = "encoded-ids-test"
SignedGlobalID.verifier = GlobalID::Verifier.new("test-secret")
ActiveRecord::Base.include(GlobalID::Identification)
EncodedIds::GlobalIdSupport.install # globalid loads after encoded_ids here, as in a plain Ruby app

class Account < ActiveRecord::Base
  has_many :users, inverse_of: :account
  has_many :organizations, inverse_of: :account
end

class User < ActiveRecord::Base
  include EncodedIds::HashidIdentifiable

  set_public_id_prefix :usr
  belongs_to :account, optional: true, inverse_of: :users
end

class Admin < User
end

class Document < ActiveRecord::Base
  include EncodedIds::HashidIdentifiable

  set_public_id_prefix :doc, min_hash_length: 12, salt: "document-salt", use_prefix_in_routes: true
end

class PhoneNumber < ActiveRecord::Base
  include EncodedIds::HashidIdentifiable

  add_public_id_segment :int
  add_public_id_segment :phn
end

class Organization < ActiveRecord::Base
  include EncodedIds::UuidIdentifiable

  set_public_id_prefix "org"
  belongs_to :account, optional: true, inverse_of: :organizations
  before_create { self.id ||= SecureRandom.uuid }
end
