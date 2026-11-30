require "test_helper"

class LedgerEngine::EntryDatabaseRulesTest < ActiveSupport::TestCase
  setup do
    LedgerEngine::Current.account_id = 1
    @book = LedgerEngine::Book.current
    @chase = LedgerEngine.account_for(nil, "Chase", unit: "USD")
    @savings = LedgerEngine.account_for(nil, "Savings", unit: "USD")
  end

  test "the database refuses an entry of zero or a negative amount written straight to it" do
    assert_equal [ true, true ], [ 0, -5 ].map { |amount| refused? { insert(amount: amount) } }
  end

  test "the database refuses a second reversal of the same entry written straight to it" do
    original = insert.rows.first.first
    insert(from_account_id: @savings.id, to_account_id: @chase.id, reverses_id: original)

    assert refused? { insert(from_account_id: @savings.id, to_account_id: @chase.id, reverses_id: original) }
  end

  test "the database refuses an entry between accounts of different units written straight to it" do
    clock = LedgerEngine.account_for(nil, "Clock", unit: "hours")

    assert refused? { insert(to_account_id: clock.id, unit: "USD") }
  end

  private

  def insert(**values)
    LedgerEngine::Entry.insert!({ account_id: 1, book_id: @book.id, from_account_id: @chase.id, to_account_id: @savings.id, amount: 10, on: Date.new(2026, 9, 1), name: "Moved", unit: "USD" }.merge(values))
  end

  def refused?
    LedgerEngine::Entry.transaction(requires_new: true) { yield }
    false
  rescue ActiveRecord::StatementInvalid
    true
  end
end
