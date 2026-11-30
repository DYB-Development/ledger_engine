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
end
