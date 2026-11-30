require "test_helper"

class LedgerEngine::BookTest < ActiveSupport::TestCase
  setup { LedgerEngine::Current.account_id = 1 }

  test "the current account has one book" do
    assert_equal LedgerEngine::Book.current, LedgerEngine::Book.current
  end

  test "another account's book cannot be read" do
    LedgerEngine::Current.account_id = 2
    other_book = LedgerEngine::Book.current
    LedgerEngine::Current.account_id = 1

    assert_nil LedgerEngine::Book.find_by(id: other_book.id)
  end
end
