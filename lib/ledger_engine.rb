require "ledger_engine/version"
require "ledger_engine/engine"

module LedgerEngine
  def self.account_for(holder, purpose, unit:)
    accounts = Book.current.accounts.create_with(unit: unit)
    holder&.new_record? ? accounts.new(holder: holder, name: purpose) : accounts.find_or_create_by!(holder: holder, name: purpose)
  end
end
