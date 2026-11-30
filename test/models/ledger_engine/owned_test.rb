require "test_helper"

class LedgerEngine::OwnedTest < ActiveSupport::TestCase
  setup do
    LedgerEngine::Current.account_id = 2
    @other_book = LedgerEngine::Book.current
    book = @other_book
    @checking = book.accounts.create!(name: "Checking", unit: "USD")
    @spent = book.accounts.create!(name: "Spent", unit: "USD")
    book.entries.create!(from_account: @checking, to_account: @spent, amount: 40, on: Date.new(2026, 11, 2))
    LedgerEngine::Current.account_id = 1
  end

  test "another account's accounts and entries cannot be read" do
    assert_equal [ 0, 0 ], [ LedgerEngine::Account.count, LedgerEngine::Entry.count ]
  end

  test "an account that links to another account's account is refused" do
    account = LedgerEngine::Book.current.accounts.build(name: "Ada's day", unit: "USD", remainder_account_id: @checking.id)

    assert_equal [ "belongs to another account" ], account.tap(&:validate).errors[:remainder_account]
  end

  test "an entry written into another account's book is refused" do
    entry = LedgerEngine::Entry.new(book_id: @other_book.id, from_account: LedgerEngine.account_for(nil, "Checking", unit: "USD"), to_account: LedgerEngine.account_for(nil, "Spent", unit: "USD"), amount: 5, on: Date.new(2026, 11, 3))

    assert_includes entry.tap(&:validate).errors[:book], "belongs to another account"
  end
end
