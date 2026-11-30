require "test_helper"

class LedgerEngine::EntryTest < ActiveSupport::TestCase
  setup do
    LedgerEngine::Current.account_id = 1
    @book = LedgerEngine::Book.current
    @checking = @book.accounts.create!(name: "Checking", unit: "USD")
    @spent = @book.accounts.create!(name: "Spent", unit: "USD")
  end

  test "an entry moves an amount on a date from one account to another" do
    @book.entries.create!(from_account: @checking, to_account: @spent, amount: 40, on: Date.new(2026, 11, 2))

    assert_equal [ [ @checking.id, @spent.id, 40, Date.new(2026, 11, 2) ] ], @book.entries.pluck(:from_account_id, :to_account_id, :amount, :on)
  end

  test "an entry of no amount is refused" do
    entry = @book.entries.build(from_account: @checking, to_account: @spent, amount: 0, on: Date.new(2026, 11, 2))

    assert_equal [ "must be greater than 0" ], entry.tap(&:validate).errors[:amount]
  end

  test "an entry between accounts of different units is refused with both units named" do
    hours = @book.accounts.create!(name: "Ada's day", unit: "hours")
    entry = @book.entries.build(from_account: @checking, to_account: hours, amount: 1, on: Date.new(2026, 11, 2))

    assert_equal [ "An entry cannot move USD into hours" ], entry.tap(&:validate).errors[:base]
  end

  test "an entry from an account to itself is refused" do
    entry = @book.entries.build(from_account: @checking, to_account: @checking, amount: 1, on: Date.new(2026, 11, 2))

    assert_equal [ "An entry moves an amount between two different accounts" ], entry.tap(&:validate).errors[:base]
  end

  test "a saved entry cannot be changed" do
    entry = @book.entries.create!(from_account: @checking, to_account: @spent, amount: 40, on: Date.new(2026, 11, 2))

    assert_raises(ActiveRecord::ReadOnlyRecord) { entry.update!(amount: 50) }
  end

  test "reversing an entry moves the same amount back and points at the entry it reverses" do
    entry = @book.entries.create!(from_account: @checking, to_account: @spent, amount: 40, on: Date.new(2026, 11, 2))

    reversal = entry.reverse!(on: Date.new(2026, 11, 5))

    assert_equal [ @spent, @checking, 40, Date.new(2026, 11, 5), entry ], [ reversal.from_account, reversal.to_account, reversal.amount, reversal.on, reversal.reverses ]
  end

  test "an entry already reversed cannot be reversed again" do
    entry = @book.entries.create!(from_account: @checking, to_account: @spent, amount: 40, on: Date.new(2026, 11, 2))
    entry.reverse!

    error = assert_raises(ActiveRecord::RecordInvalid) { entry.reverse! }

    assert_equal [ "has already been reversed" ], error.record.errors[:reverses]
  end

  test "an entry names the app's record that caused it" do
    ada = Worker.create!(name: "Ada")
    entry = @book.entries.create!(from_account: @checking, to_account: @spent, amount: 40, on: Date.new(2026, 11, 2), source: ada)

    assert_equal ada, LedgerEngine::Entry.find(entry.id).source
  end

  test "a reversal carries the name of the entry it reverses" do
    entry = @book.entries.create!(from_account: @checking, to_account: @spent, amount: 40, on: Date.new(2026, 11, 2), name: "Paper")

    assert_equal "Paper", entry.reverse!.name
  end
end
