require "test_helper"

class LedgerEngine::BookTest < ActiveSupport::TestCase
  setup { LedgerEngine::Current.account_id = 1 }

  test "the current account has one book" do
    assert_equal LedgerEngine::Book.current, LedgerEngine::Book.current
  end
end
