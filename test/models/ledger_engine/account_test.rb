require "test_helper"

class LedgerEngine::AccountTest < ActiveSupport::TestCase
  setup do
    LedgerEngine::Current.account_id = 1
    @book = LedgerEngine::Book.current
  end

  test "a book opens an account with a name and one unit" do
    @book.accounts.create!(name: "Checking", unit: "USD")

    assert_equal [ [ "Checking", "USD" ] ], @book.accounts.pluck(:name, :unit)
  end

  test "an account's balance on a date counts every entry on or before that date" do
    checking = @book.accounts.create!(name: "Checking", unit: "USD")
    spent = @book.accounts.create!(name: "Spent", unit: "USD")
    @book.entries.create!(from_account: spent, to_account: checking, amount: 100, on: Date.new(2026, 11, 1))
    @book.entries.create!(from_account: checking, to_account: spent, amount: 30, on: Date.new(2026, 11, 2))
    @book.entries.create!(from_account: checking, to_account: spent, amount: 5, on: Date.new(2026, 11, 3))

    assert_equal 70, checking.balance_on(Date.new(2026, 11, 2))
  end

  test "an account's history within a date range lists each entry with the account on the other side" do
    checking = @book.accounts.create!(name: "Checking", unit: "USD")
    spent = @book.accounts.create!(name: "Spent", unit: "USD")
    earned = @book.accounts.create!(name: "Earned", unit: "USD")
    @book.entries.create!(from_account: earned, to_account: checking, amount: 100, on: Date.new(2026, 10, 31))
    @book.entries.create!(from_account: earned, to_account: checking, amount: 80, on: Date.new(2026, 11, 1))
    @book.entries.create!(from_account: checking, to_account: spent, amount: 30, on: Date.new(2026, 11, 2))

    history = checking.history(Date.new(2026, 11, 1)..Date.new(2026, 11, 30))

    assert_equal [ [ earned, 80 ], [ spent, -30 ] ], history.map { |line| [ line.other_account, line.amount ] }
  end

  test "an account names the app's record it is kept for" do
    ada = Worker.create!(name: "Ada")
    @book.accounts.create!(name: "Ada's cash", unit: "USD", holder: ada)

    assert_equal ada, @book.accounts.find_by!(name: "Ada's cash").holder
  end
end
