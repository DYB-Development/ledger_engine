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
end
