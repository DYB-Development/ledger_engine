require "test_helper"

class LedgerEngine::PeriodAccountTest < ActiveSupport::TestCase
  setup do
    LedgerEngine::Current.account_id = 1
    @book = LedgerEngine::Book.current
    @clock = @book.accounts.create!(name: "Clock", unit: "hours")
    @unaccounted = @book.accounts.create!(name: "Unaccounted", unit: "hours")
  end

  test "an account takes an allowance, a period length, a time zone, a remainder account and an account it is refilled from" do
    day = @book.accounts.create!(name: "Ada's day", unit: "hours", allowance: 24, period_length: "day", time_zone: "America/Chicago", remainder_account: @unaccounted, refilled_from: @clock, periods_start_on: Date.new(2026, 11, 2))

    assert_equal [ 24, "day", "America/Chicago", @unaccounted, @clock, Date.new(2026, 11, 2) ], day.reload.then { |saved| [ saved.allowance, saved.period_length, saved.time_zone, saved.remainder_account, saved.refilled_from, saved.periods_start_on ] }
  end

  test "a remainder account in another unit is refused" do
    cash = @book.accounts.create!(name: "Cash", unit: "USD")
    day = @book.accounts.build(name: "Ada's day", unit: "hours", allowance: 24, period_length: "day", time_zone: "America/Chicago", remainder_account: cash, refilled_from: @clock)

    assert_equal [ "must be in hours" ], day.tap(&:validate).errors[:remainder_account]
  end

  test "a period length other than a day, a week or a month is refused" do
    day = @book.accounts.build(name: "Ada's year", unit: "hours", allowance: 24, period_length: "year", time_zone: "America/Chicago", remainder_account: @unaccounted, refilled_from: @clock)

    assert_equal [ "is not included in the list" ], day.tap(&:validate).errors[:period_length]
  end

  test "each period starts with a stored entry putting the allowance in the account on the day the period starts in its time zone" do
    day = @book.accounts.create!(name: "Ada's day", unit: "hours", allowance: 24, period_length: "day", time_zone: "America/Chicago", remainder_account: @unaccounted, refilled_from: @clock, periods_start_on: Date.new(2026, 11, 2))

    travel_to(Time.utc(2026, 11, 4, 3)) { day.refill_and_close! }

    assert_equal [ [ @clock.id, 24, Date.new(2026, 11, 2) ], [ @clock.id, 24, Date.new(2026, 11, 3) ] ], day.entries_in.where(period_part: "fill").order(:on).pluck(:from_account_id, :amount, :on)
  end

  test "at the end of each period a stored entry moves what is left to the remainder account, leaving the account at zero" do
    client = @book.accounts.create!(name: "Client work", unit: "hours")
    day = @book.accounts.create!(name: "Ada's day", unit: "hours", allowance: 24, period_length: "day", time_zone: "America/Chicago", remainder_account: @unaccounted, refilled_from: @clock, periods_start_on: Date.new(2026, 11, 2))
    @book.entries.create!(from_account: day, to_account: client, amount: 8, on: Date.new(2026, 11, 2))

    travel_to(Time.utc(2026, 11, 4, 3)) { day.refill_and_close! }

    assert_equal [ [ [ @unaccounted.id, 16, Date.new(2026, 11, 2) ] ], 0 ], [ day.entries_out.where(period_part: "close").pluck(:to_account_id, :amount, :on), day.balance_on(Date.new(2026, 11, 2)) ]
  end

  test "moving out more than the allowance leaves a negative amount that the close settles with the remainder account" do
    client = @book.accounts.create!(name: "Client work", unit: "hours")
    day = @book.accounts.create!(name: "Ada's day", unit: "hours", allowance: 24, period_length: "day", time_zone: "America/Chicago", remainder_account: @unaccounted, refilled_from: @clock, periods_start_on: Date.new(2026, 11, 2))
    @book.entries.create!(from_account: day, to_account: client, amount: 30, on: Date.new(2026, 11, 2))

    travel_to(Time.utc(2026, 11, 4, 3)) { day.refill_and_close! }

    assert_equal [ [ [ @unaccounted.id, day.id, 6 ] ], 0 ], [ LedgerEngine::Entry.where(period_part: "close").pluck(:from_account_id, :to_account_id, :amount), day.balance_on(Date.new(2026, 11, 2)) ]
  end

  test "writing the fills and closes twice records nothing new" do
    day = @book.accounts.create!(name: "Ada's day", unit: "hours", allowance: 24, period_length: "day", time_zone: "America/Chicago", remainder_account: @unaccounted, refilled_from: @clock, periods_start_on: Date.new(2026, 11, 2))
    travel_to(Time.utc(2026, 11, 4, 3)) { day.refill_and_close! }

    assert_no_difference(-> { @book.entries.count }) { travel_to(Time.utc(2026, 11, 4, 3)) { day.refill_and_close! } }
  end

  test "an account given an allowance with no start date starts its periods on that day in its time zone" do
    day = travel_to(Time.utc(2026, 11, 4, 3)) { @book.accounts.create!(name: "Ada's day", unit: "hours", allowance: 24, period_length: "day", time_zone: "America/Chicago", remainder_account: @unaccounted, refilled_from: @clock) }

    assert_equal Date.new(2026, 11, 3), day.periods_start_on
  end

  test "a new entry in a closed period reverses that period's close and writes a new one for what is now left" do
    client = @book.accounts.create!(name: "Client work", unit: "hours")
    day = @book.accounts.create!(name: "Ada's day", unit: "hours", allowance: 24, period_length: "day", time_zone: "America/Chicago", remainder_account: @unaccounted, refilled_from: @clock, periods_start_on: Date.new(2026, 11, 2))
    travel_to(Time.utc(2026, 11, 4, 3)) do
      day.refill_and_close!

      @book.entries.create!(from_account: day, to_account: client, amount: 4, on: Date.new(2026, 11, 2))
    end

    assert_equal [ [ 20 ], 0 ], [ LedgerEngine::Entry.standing.where(period_part: "close", period_starts_on: Date.new(2026, 11, 2)).pluck(:amount), day.balance_on(Date.new(2026, 11, 2)) ]
  end

  test "a past period tells how much was moved out and how much went to the remainder account" do
    client = @book.accounts.create!(name: "Client work", unit: "hours")
    day = @book.accounts.create!(name: "Ada's day", unit: "hours", allowance: 24, period_length: "day", time_zone: "America/Chicago", remainder_account: @unaccounted, refilled_from: @clock, periods_start_on: Date.new(2026, 11, 2))
    @book.entries.create!(from_account: day, to_account: client, amount: 8, on: Date.new(2026, 11, 2))
    travel_to(Time.utc(2026, 11, 4, 3)) { day.refill_and_close! }

    period = day.period_on(Date.new(2026, 11, 2))

    assert_equal [ 8, 16 ], [ period.moved_out, period.to_remainder ]
  end

  test "an account names each period that has ended without being filled and closed, and none once they are closed" do
    day = @book.accounts.create!(name: "Ada's day", unit: "hours", allowance: 24, period_length: "day", time_zone: "America/Chicago", remainder_account: @unaccounted, refilled_from: @clock, periods_start_on: Date.new(2026, 11, 2))

    before, after = travel_to(Time.utc(2026, 11, 4, 18)) { [ day.unclosed_period_starts, day.tap(&:refill_and_close!).unclosed_period_starts ] }

    assert_equal [ [ Date.new(2026, 11, 2), Date.new(2026, 11, 3) ], [] ], [ before, after ]
  end
end
