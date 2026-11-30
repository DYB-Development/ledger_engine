module LedgerEngine
  class Account < ApplicationRecord
    include Owned
    include Refilled

    Line = Data.define(:entry, :other_account, :amount)

    belongs_to :book
    belongs_to :holder, polymorphic: true, optional: true
    belongs_to :remainder_account, class_name: "LedgerEngine::Account", optional: true
    belongs_to :refilled_from, class_name: "LedgerEngine::Account", optional: true
    has_many :entries_in, class_name: "LedgerEngine::Entry", foreign_key: :to_account_id, inverse_of: :to_account, dependent: :restrict_with_exception
    has_many :entries_out, class_name: "LedgerEngine::Entry", foreign_key: :from_account_id, inverse_of: :from_account, dependent: :restrict_with_exception

    before_validation { self.periods_start_on ||= today_in_zone if refilled? && time_zone }

    validate :remainder_in_the_same_unit
    validates :period_length, inclusion: { in: PERIOD_LENGTHS }, allow_nil: true

    def balance_on(date) = entries_in.where(on: ..date).sum(:amount) - entries_out.where(on: ..date).sum(:amount)

    def history(within)
      Entry.where(on: within).where(from_account: self).or(Entry.where(on: within, to_account: self))
        .includes(:from_account, :to_account).order(:on, :id).map { |entry| line_for(entry) }
    end

    private

    def remainder_in_the_same_unit
      errors.add(:remainder_account, "must be in #{unit}") if remainder_account && remainder_account.unit != unit
    end

    def line_for(entry)
      (entry.to_account == self) ? Line.new(entry, entry.from_account, entry.amount) : Line.new(entry, entry.to_account, -entry.amount)
    end
  end
end
