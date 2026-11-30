module LedgerEngine
  class Entry < ApplicationRecord
    include Owned

    belongs_to :book
    belongs_to :from_account, class_name: "LedgerEngine::Account"
    belongs_to :to_account, class_name: "LedgerEngine::Account"
    belongs_to :reverses, class_name: "LedgerEngine::Entry", optional: true
    belongs_to :source, polymorphic: true, optional: true

    validates :amount, numericality: { greater_than: 0 }
    validate :moves_within_one_unit
    validate :moves_between_two_accounts
    validates :reverses, uniqueness: { message: "has already been reversed" }, allow_nil: true

    scope :standing, -> { where(reverses_id: nil).where.not(id: Entry.where.not(reverses_id: nil).select(:reverses_id)) }

    before_validation { self.unit = from_account&.unit }
    after_create :reclose_periods, unless: :period_part?

    def readonly? = persisted?

    def reverse!(on: self.on)
      self.class.create!(book: book, from_account: to_account, to_account: from_account, amount: amount, on: on, name: name, reverses: self, period_part: period_part, period_starts_on: period_starts_on, details: details)
    end

    private

    def reclose_periods = [ from_account, to_account ].select(&:refilled?).each { |account| account.reclose(on) }

    def moves_between_two_accounts
      return unless from_account && from_account == to_account

      errors.add(:base, "An entry moves an amount between two different accounts")
    end

    def moves_within_one_unit
      return unless from_account && to_account && from_account.unit != to_account.unit

      errors.add(:base, "An entry cannot move #{from_account.unit} into #{to_account.unit}")
    end
  end
end
