# frozen_string_literal: true

module EncodedIds
  # Makes find accept public IDs and encoded IDs on the model class and on its relations,
  # so User.find, User.where(...).find and account.users.find all behave the same.
  #
  # The model must define encoded_ids_lookup_id(string), which returns the primary key
  # to look up or raises ActiveRecord::RecordNotFound.
  module Finder
    def self.install(model)
      model.extend(self)
      install_relations(model)
    end

    def self.install_relations(model)
      # Every relation class Rails generates per model, including CollectionProxy:
      # a loaded association with inverse_of finds by scan and never reaches the relation.
      ActiveRecord::Delegation.delegated_classes.each do |base|
        delegate_class = model.relation_delegate_class(base)
        delegate_class.prepend(RelationFind) unless delegate_class <= RelationFind
      end
    end

    def self.translate(model, args)
      args.map do |arg|
        case arg
        when String then model.encoded_ids_lookup_id(arg)
        when Array then arg.map { |id| id.is_a?(String) ? model.encoded_ids_lookup_id(id) : id }
        else arg
        end
      end
    end

    # STI subclasses get their own relation classes.
    def inherited(subclass)
      super
      Finder.install_relations(subclass)
    end

    def find(*args, &block)
      return super if block

      super(*Finder.translate(self, args))
    end

    module RelationFind
      def find(*args, &block)
        return super if block

        super(*Finder.translate(klass, args))
      end
    end
  end
end
