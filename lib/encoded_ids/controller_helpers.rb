# frozen_string_literal: true

module EncodedIds
  # Controller helpers for looking up records by public_id, encoded ID or internal ID
  #
  # Automatically included in all controllers via Railtie
  #
  # Usage:
  #   # Find or return nil
  #   user = find_by_any_id(User, params[:user_id])
  #
  #   # Find or raise RecordNotFound
  #   user = find_by_any_id!(User, params[:user_id])
  #
  module ControllerHelpers
    extend ActiveSupport::Concern

    # Find a record by public_id (with prefix), hashid or encoded UUID (without prefix).
    # Raw integer IDs from params work only when allow_raw_ids is on.
    def find_by_any_id(model_class, id)
      find_by_any_id!(model_class, id)
    rescue ActiveRecord::RecordNotFound
      nil
    end

    def find_by_any_id!(model_class, id)
      raise ActiveRecord::RecordNotFound.new("Couldn't find #{model_class.name} without an ID", model_class.name) if id.blank?

      model_class.find(id)
    end
  end
end
