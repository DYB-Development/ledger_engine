module LedgerEngine
  module Owned
    extend ActiveSupport::Concern

    included do
      default_scope { where(account_id: Current.account_id!) }

      validate :links_within_the_account
    end

    private

    def links_within_the_account
      self.class.reflect_on_all_associations(:belongs_to).each do |link|
        next if link.polymorphic? || !link.klass.include?(Owned)

        linked_id = self[link.foreign_key]
        errors.add(link.name, "belongs to another account") if linked_id && !link.klass.exists?(linked_id)
      end
    end
  end
end
