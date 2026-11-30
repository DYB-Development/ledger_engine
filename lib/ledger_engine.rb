require "ledger_engine/version"
require "ledger_engine/engine"

module LedgerEngine
  Written = Data.define(:written_at, :on, :amount)

  def self.account_for(holder, purpose, unit:)
    accounts = Book.current.accounts.create_with(unit: unit)
    holder&.new_record? ? accounts.new(holder: holder, name: purpose) : accounts.find_or_create_by!(holder: holder, name: purpose)
  end

  def self.day_account_for(holder, time_zone:, from:)
    book = Book.current
    clock = book.accounts.create_with(unit: "hours").find_or_create_by!(holder: nil, name: "Clock")
    unaccounted = account_for(holder, "Unaccounted", unit: "hours")
    day = book.accounts.create_with(unit: "hours", allowance: 24, period_length: "day", time_zone: time_zone, remainder_account: unaccounted, refilled_from: clock, periods_start_on: from)
      .find_or_create_by!(holder: holder, name: "Day")
    day.update!(periods_start_on: from) if from < day.periods_start_on
    day
  end

  def self.keep_entry(source, from:, to:, amount:, on:, name:, details: {})
    values = { from_account: from, to_account: to, amount: amount, on: on, name: name, details: details.deep_stringify_keys }
    standing = Entry.standing.where(source: source).last
    return if standing && values.all? { |part, value| standing.public_send(part) == value }

    standing&.reverse!
    Book.current.entries.create!(**values, source: source) unless amount.to_d.zero?
  end

  def self.reverse_entry(source) = Entry.standing.where(source: source).last&.reverse!

  def self.entry_problems(from:, to:, amount:, on:, name:)
    entry = Book.current.entries.build(from_account: from, to_account: to, amount: amount, on: on, name: name)
    entry.valid? ? [] : entry.errors.full_messages
  end

  def self.write_entry(source, from:, to:, amount:, on:, name:, details: {})
    Book.current.entries.create!(from_account: from, to_account: to, amount: amount, on: on, name: name, details: details, source: source).id
  end

  def self.entries_written_by(source)
    written = Entry.where(source: source)
    written.or(Entry.where(reverses_id: written.select(:id))).order(:id).map do |entry|
      Written.new(written_at: entry.created_at, on: entry.on, amount: entry.reverses_id? ? -entry.amount : entry.amount)
    end
  end

  def self.entries?(source) = Entry.exists?(source: source)

  def self.balance_of(holders, purpose, on:)
    accounts = Account.where(holder: holders, name: purpose).select(:id)
    Entry.where(to_account_id: accounts, on: ..on).sum(:amount) - Entry.where(from_account_id: accounts, on: ..on).sum(:amount)
  end
end
