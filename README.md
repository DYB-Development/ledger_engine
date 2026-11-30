# ledger_engine

Double-entry books of accounts and entries for Rails apps.

Each current account of the host app has one book. A book holds accounts, each
in one unit, and entries that move a positive amount from one account to
another account in the same unit. A saved entry is never edited. It is reversed
by a second entry that moves the same amount back, and an entry can be reversed
once. An account can be refilled with an allowance at the start of each day,
week or month and closed into a remainder account at the end of it.

ledger_engine runs on PostgreSQL only. Its tables use a check constraint, a
unique index and composite foreign keys that keep amounts positive, reversals
single and each entry inside its accounts' unit.

## Installation

Add the gem to the app's Gemfile:

```ruby
gem "ledger_engine"
```

Copy its migration into the app and run it:

```bash
bin/rails ledger_engine:install:migrations
bin/rails db:migrate
```

This creates `ledger_engine_books`, `ledger_engine_accounts` and
`ledger_engine_entries`.

## The current account

Every read and write is scoped to `LedgerEngine::Current.account_id`. The app
sets it once per request or job, from whatever it calls its own account:

```ruby
LedgerEngine::Current.account_id = current_account.id
```

Records kept for another account id are never returned, and a record that links
to one is refused. With no current account set, reading or opening a book
raises `LedgerEngine::Current::NoAccount`.

## Use

```ruby
cash = LedgerEngine.account_for(customer, "Cash", unit: "USD")
spent = LedgerEngine.account_for(nil, "Spent", unit: "USD")

LedgerEngine.keep_entry(invoice, from: cash, to: spent, amount: 40, on: Date.current, name: "Paper")
LedgerEngine.balance_of([ customer ], "Cash", on: Date.current)
```

| Method | What it does |
| --- | --- |
| `account_for(holder, purpose, unit:)` | Opens the account for a record and a purpose once and finds it after that. |
| `day_account_for(holder, time_zone:, from:)` | Opens an hours account refilled with 24 each day that closes into the holder's `Unaccounted` account. |
| `keep_entry(source, from:, to:, amount:, on:, name:, details: {})` | Writes a record's entry, reversing and replacing its standing entry when the values differ and writing nothing when they match. |
| `reverse_entry(source)` | Reverses a record's standing entry. |
| `entry_problems(from:, to:, amount:, on:, name:)` | Lists the reasons an entry would be refused. |
| `write_entry(source, from:, to:, amount:, on:, name:, details: {})` | Writes an entry for a record beside any it already wrote and returns its id. |
| `entries_written_by(source)` | Lists a record's entries and their reversals in the order they were written. |
| `entries?(source)` | Says whether a record has written an entry. |
| `balance_of(holders, purpose, on:)` | Totals the balance of several records' accounts for a purpose on a date. |
| `balances_by_holder(holders, purpose)` | Gives each record's balance for a purpose under its id. |
| `standing_entries_by_source(source_type)` | Gives the standing entry of every record of one type under its id. |
| `unclosed_periods` | Lists every refilled account's ended periods that were never closed. |
| `account_used?(holder, purpose)` | Says whether any entry has moved a record's account for a purpose. |
| `moved_within(holder, purpose, within:)` | Totals what moved into a record's account within a date range. |
| `history_of(holders, purpose, within:, periods: true, standing: false)` | Lists each move of several records' accounts for a purpose with the other side of each. |
| `moves_of_every(purpose, within:)` | Lists the moves of every account with a purpose, leaving out period fills and closes. |

An entry written into a period that has already closed closes that period
again with the new remainder.

## Closing periods

`LedgerEngine::ClosePeriodsJob` fills and closes the refilled accounts of every
book, setting `LedgerEngine::Current` to each book's account in turn. Schedule
it with the app's own job runner, for example hourly.

## Development

The tests run against PostgreSQL:

```bash
bundle install
bin/rails db:create db:schema:load
bin/rails test
bundle exec rubocop
```

## License

MIT. See `MIT-LICENSE`.
