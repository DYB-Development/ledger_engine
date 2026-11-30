require "ledger_engine/version"
require "ledger_engine/engine"

module LedgerEngine
  Move = Data.define(:on, :name, :other_account, :other_holder, :amount, :reversal, :details)
  Written = Data.define(:written_at, :on, :amount)
  Unclosed = Data.define(:account_name, :holder, :starts_on)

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

  def self.balances_by_holder(holders, purpose)
    holder_of = Account.where(holder: holders, name: purpose).pluck(:id, :holder_id).to_h
    moved_in = Entry.where(to_account_id: holder_of.keys).group(:to_account_id).sum(:amount)
    moved_out = Entry.where(from_account_id: holder_of.keys).group(:from_account_id).sum(:amount)
    holder_of.to_h { |account_id, holder_id| [ holder_id, moved_in.fetch(account_id, 0) - moved_out.fetch(account_id, 0) ] }
  end

  def self.standing_entries_by_source(source_type)
    written = Entry.where(source_type: source_type)
    standing = written.merge(Entry.standing).order(:id).to_h do |entry|
      [ entry.source_id, { from_account_id: entry.from_account_id, to_account_id: entry.to_account_id, amount: entry.amount, on: entry.on } ]
    end
    written.distinct.pluck(:source_id).to_h { |source_id| [ source_id, standing[source_id] ] }
  end

  def self.unclosed_periods
    Account.where.not(allowance: nil).includes(:holder).order(:id).flat_map do |account|
      account.unclosed_period_starts.map { |start| Unclosed.new(account_name: account.name, holder: account.holder, starts_on: start) }
    end
  end

  def self.account_used?(holder, purpose)
    accounts = Account.where(holder: holder, name: purpose).select(:id)
    Entry.where(to_account_id: accounts).or(Entry.where(from_account_id: accounts)).exists?
  end

  def self.moved_within(holder, purpose, within:)
    accounts = Account.where(holder: holder, name: purpose).select(:id)
    Entry.where(to_account_id: accounts, on: within).sum(:amount) - Entry.where(from_account_id: accounts, on: within).sum(:amount)
  end

  def self.history_of(holders, purpose, within:, periods: true, standing: false)
    ids = Account.where(holder: holders, name: purpose).ids
    entries = Entry.where(on: within).where(to_account_id: ids).or(Entry.where(on: within, from_account_id: ids))
    entries = entries.where(period_part: nil) unless periods
    entries = entries.merge(Entry.standing) if standing
    entries.includes(from_account: :holder, to_account: :holder).order(:on, :id).map { |entry| move_of(entry, ids) }
  end

  def self.moves_of_every(purpose, within:)
    accounts = Account.where(name: purpose).select(:id)
    Entry.where(on: within, period_part: nil).where(to_account_id: accounts).or(Entry.where(on: within, period_part: nil, from_account_id: accounts))
      .joins(:to_account).select("ledger_engine_entries.*", "ledger_engine_accounts.name AS to_account_name").order(:on, :id).map do |entry|
        Move.new(on: entry.on, name: entry.name, other_account: nil, other_holder: nil, amount: (entry.to_account_name == purpose) ? entry.amount : -entry.amount, reversal: entry.reverses_id?, details: entry.details)
      end
  end

  def self.move_of(entry, ids)
    coming_in = ids.include?(entry.to_account_id)
    other = coming_in ? entry.from_account : entry.to_account
    Move.new(on: entry.on, name: entry.name, other_account: other.name, other_holder: other.holder, amount: coming_in ? entry.amount : -entry.amount, reversal: entry.reverses_id?, details: entry.details)
  end
  private_class_method :move_of
end
