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
end
