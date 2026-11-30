require "test_helper"

class MigrationsTest < ActiveSupport::TestCase
  test "running the gem's migrations gives the app tables for books, accounts and entries" do
    tables = %w[ledger_engine_books ledger_engine_accounts ledger_engine_entries]

    assert_equal tables, tables.select { |table| ActiveRecord::Base.connection.table_exists?(table) }
  end
end
