# frozen_string_literal: true

require "spec_helper"

RSpec.describe EncodedIds::ControllerHelpers do
  let(:controller) { Class.new { include EncodedIds::ControllerHelpers }.new }
  let!(:user) { User.create! }

  it "finds by public_id and hashid" do
    expect(controller.find_by_any_id(User, user.public_id)).to eq(user)
    expect(controller.find_by_any_id(User, user.hashid)).to eq(user)
  end

  it "returns nil for blank, unknown or raw IDs" do
    expect(controller.find_by_any_id(User, "")).to be_nil
    expect(controller.find_by_any_id(User, "usr_nothash")).to be_nil
    expect(controller.find_by_any_id(User, user.id.to_s)).to be_nil
  end

  it "raises with the bang version" do
    expect { controller.find_by_any_id!(User, nil) }.to raise_error(ActiveRecord::RecordNotFound)
    expect { controller.find_by_any_id!(User, "usr_nothash") }.to raise_error(ActiveRecord::RecordNotFound)
  end
end
