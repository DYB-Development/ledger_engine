require "test_helper"

class LedgerEngineTest < ActiveSupport::TestCase
  setup { LedgerEngine::Current.account_id = 1 }

  test "it has a version number" do
    assert LedgerEngine::VERSION
  end

  test "the account for a record and a purpose is opened once and found after that" do
    soap = Worker.create!(name: "Truck soap")

    first = LedgerEngine.account_for(soap, "Bought", unit: "soap")

    assert_equal [ first, "Bought", "soap", soap ], [ LedgerEngine.account_for(soap, "Bought", unit: "soap"), first.name, first.unit, first.holder ]
  end

  test "the account for a record not yet saved is built and left unsaved" do
    account = LedgerEngine.account_for(Worker.new(name: "Ada"), "Time", unit: "hours")

    assert_predicate account, :new_record?
  end

  test "a worker's day account holds 24 hours a day in their time zone and closes to their own unaccounted account" do
    ada = Worker.create!(name: "Ada")

    day = LedgerEngine.day_account_for(ada, time_zone: "America/Chicago", from: Date.new(2026, 11, 2))

    assert_equal [ 24, "day", "America/Chicago", Date.new(2026, 11, 2), ada, "Unaccounted", ada, "hours" ], [ day.allowance, day.period_length, day.time_zone, day.periods_start_on, day.holder, day.remainder_account.name, day.remainder_account.holder, day.unit ]
  end

  test "a day account asked for an earlier day starts its days from that day" do
    washer = Worker.create!(name: "Pressure washer")
    LedgerEngine.day_account_for(washer, time_zone: "America/Chicago", from: Date.new(2026, 11, 2))

    assert_equal Date.new(2026, 10, 30), LedgerEngine.day_account_for(washer, time_zone: "America/Chicago", from: Date.new(2026, 10, 30)).periods_start_on
  end

  test "keeping a record's entry with new values reverses the standing entry and writes the new one" do
    book = LedgerEngine::Book.current
    checking = book.accounts.create!(name: "Checking", unit: "USD")
    spent = book.accounts.create!(name: "Spent", unit: "USD")
    paper = Worker.create!(name: "Paper")
    values = { from: checking, to: spent, amount: 40, on: Date.new(2026, 11, 2), name: "Paper" }

    LedgerEngine.keep_entry(paper, **values)
    LedgerEngine.keep_entry(paper, **values, amount: 55)

    assert_equal [ [ checking.id, spent.id, 40 ], [ spent.id, checking.id, 40 ], [ checking.id, spent.id, 55 ] ], book.entries.order(:id).pluck(:from_account_id, :to_account_id, :amount)
  end

  test "keeping a record's entry with the values of its standing entry writes nothing" do
    book = LedgerEngine::Book.current
    checking = book.accounts.create!(name: "Checking", unit: "USD")
    spent = book.accounts.create!(name: "Spent", unit: "USD")
    paper = Worker.create!(name: "Paper")
    values = { from: checking, to: spent, amount: 40, on: Date.new(2026, 11, 2), name: "Paper" }
    LedgerEngine.keep_entry(paper, **values)

    assert_no_difference(-> { book.entries.count }) { LedgerEngine.keep_entry(paper, **values) }
  end

  test "a record's entry keeps the details it was written with, and changing only the details writes a new version" do
    book = LedgerEngine::Book.current
    checking = book.accounts.create!(name: "Checking", unit: "USD")
    spent = book.accounts.create!(name: "Spent", unit: "USD")
    paper = Worker.create!(name: "Paper")
    values = { from: checking, to: spent, amount: 40, on: Date.new(2026, 11, 2), name: "Paper" }

    LedgerEngine.keep_entry(paper, **values, details: { started_at: "08:00" })
    LedgerEngine.keep_entry(paper, **values, details: { "started_at" => "09:00" })

    assert_equal [ { "started_at" => "08:00" }, { "started_at" => "08:00" }, { "started_at" => "09:00" } ], book.entries.order(:id).pluck(:details)
  end

  test "keeping a record's entry at an amount of zero reverses the standing entry and writes no new one" do
    book = LedgerEngine::Book.current
    checking = book.accounts.create!(name: "Checking", unit: "USD")
    spent = book.accounts.create!(name: "Spent", unit: "USD")
    paper = Worker.create!(name: "Paper")
    LedgerEngine.keep_entry(paper, from: checking, to: spent, amount: 40, on: Date.new(2026, 11, 2), name: "Paper")

    LedgerEngine.keep_entry(paper, from: checking, to: spent, amount: 0, on: Date.new(2026, 11, 2), name: "Paper")

    assert_equal [ [ checking.id, spent.id, 40 ], [ spent.id, checking.id, 40 ] ], book.entries.order(:id).pluck(:from_account_id, :to_account_id, :amount)
  end

  test "reversing a record's entry moves its amount back and keeps both rows" do
    book = LedgerEngine::Book.current
    checking = book.accounts.create!(name: "Checking", unit: "USD")
    spent = book.accounts.create!(name: "Spent", unit: "USD")
    paper = Worker.create!(name: "Paper")
    LedgerEngine.keep_entry(paper, from: checking, to: spent, amount: 40, on: Date.new(2026, 11, 2), name: "Paper")

    LedgerEngine.reverse_entry(paper)

    assert_equal [ [ checking.id, spent.id, 40 ], [ spent.id, checking.id, 40 ] ], book.entries.order(:id).pluck(:from_account_id, :to_account_id, :amount)
  end

  test "the problems with an entry are the reasons it would be refused" do
    book = LedgerEngine::Book.current
    checking = book.accounts.create!(name: "Checking", unit: "USD")
    spent = book.accounts.create!(name: "Spent", unit: "USD")

    assert_equal [ [ "Amount must be greater than 0" ], [] ], [ -5, 40 ].map { |amount| LedgerEngine.entry_problems(from: checking, to: spent, amount: amount, on: Date.new(2026, 11, 2), name: "Paper") }
  end

  test "writing a record's entry records it beside any it already wrote and returns its id" do
    book = LedgerEngine::Book.current
    checking = book.accounts.create!(name: "Checking", unit: "USD")
    spent = book.accounts.create!(name: "Spent", unit: "USD")
    paper = Worker.create!(name: "Paper")
    values = { from: checking, to: spent, amount: 40, on: Date.new(2026, 11, 2), name: "Paper", details: { "sheets" => 500 } }
    first = LedgerEngine.write_entry(paper, **values)

    second = LedgerEngine.write_entry(paper, **values)

    assert_equal [ [ first, paper, 40, { "sheets" => 500 } ], [ second, paper, 40, { "sheets" => 500 } ] ], book.entries.order(:id).map { |entry| [ entry.id, entry.source, entry.amount, entry.details ] }
  end

  test "the entries a record wrote are listed with their reversals in the order they were written, each reversal taking its amount back" do
    ada = Worker.create!(name: "Ada")
    day = LedgerEngine.account_for(ada, "Day", unit: "hours")
    roof = LedgerEngine.account_for(nil, "Roof wash", unit: "hours")
    LedgerEngine.keep_entry(ada, from: day, to: roof, amount: 6, on: Date.new(2026, 9, 18), name: "Roof wash")
    LedgerEngine.keep_entry(ada, from: day, to: roof, amount: 4, on: Date.new(2026, 9, 18), name: "Roof wash")

    assert_equal [ 6, -6, 4 ], LedgerEngine.entries_written_by(ada).map(&:amount)
  end

  test "a record has entries once it has written one" do
    book = LedgerEngine::Book.current
    checking = book.accounts.create!(name: "Checking", unit: "USD")
    spent = book.accounts.create!(name: "Spent", unit: "USD")
    paper = Worker.create!(name: "Paper")
    LedgerEngine.write_entry(paper, from: checking, to: spent, amount: 40, on: Date.new(2026, 11, 2), name: "Paper")

    assert_equal [ true, false ], [ paper, Worker.create!(name: "Pens") ].map { |record| LedgerEngine.entries?(record) }
  end

  test "the balance of several records' accounts for a purpose on a date is their total on that date" do
    first = Worker.create!(name: "First batch")
    second = Worker.create!(name: "Second batch")
    bought = LedgerEngine.account_for(nil, "Bought", unit: "soap")
    LedgerEngine.write_entry(first, from: bought, to: LedgerEngine.account_for(first, "On hand", unit: "soap"), amount: 20, on: Date.new(2026, 9, 1), name: "Bought")
    LedgerEngine.write_entry(second, from: bought, to: LedgerEngine.account_for(second, "On hand", unit: "soap"), amount: 5, on: Date.new(2026, 9, 15), name: "Bought")

    assert_equal [ 20, 25 ], [ Date.new(2026, 9, 10), Date.new(2026, 9, 20) ].map { |date| LedgerEngine.balance_of([ first, second ], "On hand", on: date) }
  end

  test "the balances of many records' accounts for a purpose come back under each record's id, counting every date" do
    first = Worker.create!(name: "First batch")
    second = Worker.create!(name: "Second batch")
    bought = LedgerEngine.account_for(nil, "Bought", unit: "soap")
    used = LedgerEngine.account_for(nil, "Used", unit: "soap")
    first_on_hand = LedgerEngine.account_for(first, "On hand", unit: "soap")
    LedgerEngine.write_entry(first, from: bought, to: first_on_hand, amount: 20, on: Date.new(2026, 9, 1), name: "Bought")
    LedgerEngine.write_entry(first, from: first_on_hand, to: used, amount: 10, on: Date.new(2026, 9, 10), name: "Used")
    LedgerEngine.write_entry(second, from: bought, to: LedgerEngine.account_for(second, "On hand", unit: "soap"), amount: 5, on: Date.current + 30, name: "Bought")

    assert_equal({ first.id => 10, second.id => 5 }, LedgerEngine.balances_by_holder(Worker.all, "On hand"))
  end

  test "the standing entry of every record of one type that wrote to the books comes back under its id, with nothing for a record whose entries were all reversed" do
    kept = Worker.create!(name: "Kept batch")
    removed = Worker.create!(name: "Removed batch")
    bought = LedgerEngine.account_for(nil, "Bought", unit: "soap")
    LedgerEngine.keep_entry(kept, from: bought, to: LedgerEngine.account_for(kept, "On hand", unit: "soap"), amount: 20, on: Date.new(2026, 9, 1), name: "Bought")
    LedgerEngine.keep_entry(removed, from: bought, to: LedgerEngine.account_for(removed, "On hand", unit: "soap"), amount: 5, on: Date.new(2026, 9, 2), name: "Bought")
    LedgerEngine.reverse_entry(removed)

    standing = LedgerEngine.standing_entries_by_source("Worker")

    assert_equal [ [ kept.id, removed.id ], [ 20, Date.new(2026, 9, 1) ], nil ], [ standing.keys.sort, standing[kept.id].values_at(:amount, :on), standing[removed.id] ]
  end

  test "every refilled account's ended periods that were never closed are listed with the account's name, its holder and the day each period started" do
    washer = Worker.create!(name: "Pressure washer")
    LedgerEngine.day_account_for(washer, time_zone: "America/Chicago", from: Date.new(2026, 11, 2))

    unclosed = travel_to(Time.utc(2026, 11, 3, 18)) { LedgerEngine.unclosed_periods }

    assert_equal [ [ "Day", washer, Date.new(2026, 11, 2) ] ], unclosed.map { |period| [ period.account_name, period.holder, period.starts_on ] }
  end

  test "a record's account for a purpose is used once any entry moves it, even one later reversed" do
    batch = Worker.create!(name: "Batch")
    soap = Worker.create!(name: "Truck soap")
    LedgerEngine.account_for(soap, "Used", unit: "soap")
    LedgerEngine.keep_entry(batch, from: LedgerEngine.account_for(nil, "Bought", unit: "soap"), to: LedgerEngine.account_for(batch, "On hand", unit: "soap"), amount: 20, on: Date.new(2026, 9, 1), name: "Bought")
    LedgerEngine.reverse_entry(batch)

    assert_equal [ true, false ], [ LedgerEngine.account_used?(batch, "On hand"), LedgerEngine.account_used?(soap, "Used") ]
  end

  test "the amount moved into a record's account within a date range counts only that range" do
    washer = Worker.create!(name: "Pressure washer")
    dana = Worker.create!(name: "Dana Reyes")
    day = LedgerEngine.day_account_for(washer, time_zone: "America/Chicago", from: Date.new(2026, 11, 1))
    time = LedgerEngine.account_for(dana, "Time", unit: "hours")
    [ [ Date.new(2026, 10, 31), 1 ], [ Date.new(2026, 11, 2), 3 ], [ Date.new(2026, 11, 20), 2 ], [ Date.new(2026, 12, 1), 4 ] ].each do |on, hours|
      LedgerEngine::Book.current.entries.create!(from_account: day, to_account: time, amount: hours, on: on, name: "Work")
    end

    assert_equal 5, LedgerEngine.moved_within(dana, "Time", within: Date.new(2026, 11, 1)..Date.new(2026, 11, 30))
  end

  test "the history of several records' accounts for a purpose lists each entry that moved them, with the account on the other side" do
    batch = Worker.create!(name: "Batch")
    on_hand = LedgerEngine.account_for(batch, "On hand", unit: "soap")
    LedgerEngine.write_entry(batch, from: LedgerEngine.account_for(nil, "Bought", unit: "soap"), to: on_hand, amount: 20, on: Date.new(2026, 9, 1), name: "Bought")
    LedgerEngine.write_entry(batch, from: on_hand, to: LedgerEngine.account_for(nil, "Used", unit: "soap"), amount: 10, on: Date.new(2026, 9, 10), name: "Used")

    history = LedgerEngine.history_of([ batch ], "On hand", within: Date.new(2026, 9, 1)..Date.new(2026, 9, 30))

    assert_equal [ [ Date.new(2026, 9, 1), "Bought", 20 ], [ Date.new(2026, 9, 10), "Used", -10 ] ], history.map { |line| [ line.on, line.other_account, line.amount ] }
  end

  test "a history can leave out period fills and closes and names the record on the other side of each move" do
    washer = Worker.create!(name: "Pressure washer")
    dana = Worker.create!(name: "Dana Reyes")
    day = LedgerEngine.day_account_for(washer, time_zone: "America/Chicago", from: Date.new(2026, 11, 2))
    LedgerEngine.keep_entry(washer, from: day, to: LedgerEngine.account_for(dana, "Time", unit: "hours"), amount: 3, on: Date.new(2026, 11, 2), name: "Driveway")
    travel_to(Time.utc(2026, 11, 4, 12)) { day.refill_and_close! }

    moves = LedgerEngine.history_of([ washer ], "Day", within: Date.new(2026, 11, 2)..Date.new(2026, 11, 2), periods: false)

    assert_equal [ [ dana, -3 ] ], moves.map { |move| [ move.other_holder, move.amount ] }
  end

  test "a history can leave out every entry that was reversed and every reversal" do
    book = LedgerEngine::Book.current
    checking = book.accounts.create!(name: "Checking", unit: "USD")
    spent = book.accounts.create!(name: "Spent", unit: "USD")
    book.entries.create!(from_account: checking, to_account: spent, amount: 40, on: Date.new(2026, 9, 2), name: "Fuel").reverse!
    book.entries.create!(from_account: checking, to_account: spent, amount: 30, on: Date.new(2026, 9, 3), name: "Parking")

    moves = LedgerEngine.history_of([ nil ], "Spent", within: Date.new(2026, 9, 1)..Date.new(2026, 9, 30), standing: true)

    assert_equal [ [ "Parking", 30 ] ], moves.map { |move| [ move.name, move.amount ] }
  end

  test "the moves of every account with a purpose in a date range leave out period fills and closes and carry each entry's details" do
    washer = Worker.create!(name: "Pressure washer")
    day = LedgerEngine.day_account_for(washer, time_zone: "America/Chicago", from: Date.new(2026, 11, 2))
    overhead = LedgerEngine.account_for(washer, "Overhead", unit: "hours")
    LedgerEngine.keep_entry(washer, from: day, to: overhead, amount: 3, on: Date.new(2026, 11, 2), name: "Driveway", details: { "resource_id" => washer.id })
    LedgerEngine.reverse_entry(washer)
    travel_to(Time.utc(2026, 11, 4, 12)) { day.refill_and_close! }

    moves = LedgerEngine.moves_of_every("Day", within: Date.new(2026, 11, 1)..Date.new(2026, 11, 30))

    assert_equal [ [ "Driveway", -3, false, { "resource_id" => washer.id } ], [ "Driveway", 3, true, { "resource_id" => washer.id } ] ], moves.map { |move| [ move.name, move.amount, move.reversal, move.details ] }
  end
end
