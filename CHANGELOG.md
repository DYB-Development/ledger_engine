# Changelog

All notable changes to this project are documented here, following
[Keep a Changelog](https://keepachangelog.com/en/1.1.0/) and
[Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [Unreleased]

### Added
- Mountable `LedgerEngine` Rails engine on PostgreSQL.
- Books, accounts and entries scoped to `LedgerEngine::Current.account_id`.
- Entries that are never edited and are reversed once, with the database refusing an amount of zero or less, a second reversal and a move between units.
- Accounts refilled and closed each day, week or month, and `LedgerEngine::ClosePeriodsJob` to fill and close them in every book.
- Methods on `LedgerEngine` to open accounts, keep, write and reverse entries, and read balances and histories.
