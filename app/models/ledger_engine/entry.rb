module LedgerEngine
  class Entry < ApplicationRecord
    include Owned

    belongs_to :book
    belongs_to :from_account, class_name: "LedgerEngine::Account"
    belongs_to :to_account, class_name: "LedgerEngine::Account"

    validates :amount, numericality: { greater_than: 0 }
    validate :moves_within_one_unit

    before_validation { self.unit = from_account&.unit }

    private

    def moves_within_one_unit
      return unless from_account && to_account && from_account.unit != to_account.unit

      errors.add(:base, "An entry cannot move #{from_account.unit} into #{to_account.unit}")
    end
  end
end
