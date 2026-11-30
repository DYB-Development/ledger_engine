module LedgerEngine
  class Account < ApplicationRecord
    include Owned

    belongs_to :book
    has_many :entries_in, class_name: "LedgerEngine::Entry", foreign_key: :to_account_id, inverse_of: :to_account, dependent: :restrict_with_exception
    has_many :entries_out, class_name: "LedgerEngine::Entry", foreign_key: :from_account_id, inverse_of: :from_account, dependent: :restrict_with_exception

    def balance_on(date) = entries_in.where(on: ..date).sum(:amount) - entries_out.where(on: ..date).sum(:amount)
  end
end
