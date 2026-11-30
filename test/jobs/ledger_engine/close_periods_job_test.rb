require "test_helper"

class LedgerEngine::ClosePeriodsJobTest < ActiveSupport::TestCase
  test "the job writes the due fills for every owner's book" do
    days = [ 1, 2 ].map do |owner_id|
      LedgerEngine::Current.set(account_id: owner_id) do
        book = LedgerEngine::Book.current
        clock = book.accounts.create!(name: "Clock", unit: "hours")
        unaccounted = book.accounts.create!(name: "Unaccounted", unit: "hours")
        book.accounts.create!(name: "Day", unit: "hours", allowance: 24, period_length: "day", time_zone: "America/Chicago", remainder_account: unaccounted, refilled_from: clock, periods_start_on: Date.new(2026, 11, 3))
      end
    end

    travel_to(Time.utc(2026, 11, 3, 18)) { LedgerEngine::ClosePeriodsJob.perform_now }

    assert_equal [ 1, 1 ], days.map { |day| LedgerEngine::Entry.unscoped.where(to_account_id: day.id, period_part: "fill").count }
  end

  test "a period left unclosed is closed the next time the job runs, with its close dated on the day the period ended" do
    day = LedgerEngine::Current.set(account_id: 1) do
      book = LedgerEngine::Book.current
      clock = book.accounts.create!(name: "Clock", unit: "hours")
      unaccounted = book.accounts.create!(name: "Unaccounted", unit: "hours")
      book.accounts.create!(name: "Day", unit: "hours", allowance: 24, period_length: "day", time_zone: "America/Chicago", remainder_account: unaccounted, refilled_from: clock, periods_start_on: Date.new(2026, 11, 3))
    end

    travel_to(Time.utc(2026, 11, 6, 18)) { LedgerEngine::ClosePeriodsJob.perform_now }

    assert_equal [ Date.new(2026, 11, 3), Date.new(2026, 11, 4), Date.new(2026, 11, 5) ], LedgerEngine::Entry.unscoped.where(from_account_id: day.id, period_part: "close").order(:on).pluck(:on)
  end
end
