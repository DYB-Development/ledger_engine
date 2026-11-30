# This file is auto-generated from the current state of the database. Instead
# of editing this file, please use the migrations feature of Active Record to
# incrementally modify your database, and then regenerate this schema definition.
#
# This file is the source Rails uses to define your schema when running `bin/rails
# db:schema:load`. When creating a new database, `bin/rails db:schema:load` tends to
# be faster and is potentially less error prone than running all of your
# migrations from scratch. Old migrations may fail to apply correctly if those
# migrations use external dependencies or application code.
#
# It's strongly recommended that you check this file into your version control system.

ActiveRecord::Schema[8.1].define(version: 2026_11_30_190224) do
  # These are extensions that must be enabled in order to support this database
  enable_extension "pg_catalog.plpgsql"

  create_table "ledger_engine_accounts", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.bigint "book_id", null: false
    t.string "name", null: false
    t.string "unit", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "holder_type"
    t.bigint "holder_id"
    t.decimal "allowance", precision: 16, scale: 4
    t.string "period_length"
    t.string "time_zone"
    t.date "periods_start_on"
    t.bigint "remainder_account_id"
    t.bigint "refilled_from_id"
    t.index ["account_id"], name: "index_ledger_engine_accounts_on_account_id"
    t.index ["book_id"], name: "index_ledger_engine_accounts_on_book_id"
    t.index ["holder_type", "holder_id"], name: "index_ledger_engine_accounts_on_holder"
    t.index ["id", "unit"], name: "index_ledger_engine_accounts_on_id_and_unit", unique: true
    t.index ["refilled_from_id"], name: "index_ledger_engine_accounts_on_refilled_from_id"
    t.index ["remainder_account_id"], name: "index_ledger_engine_accounts_on_remainder_account_id"
  end

  create_table "ledger_engine_books", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["account_id"], name: "index_ledger_engine_books_on_account_id", unique: true
  end

  create_table "ledger_engine_entries", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.bigint "book_id", null: false
    t.bigint "from_account_id", null: false
    t.bigint "to_account_id", null: false
    t.decimal "amount", precision: 16, scale: 4, null: false
    t.date "on", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.bigint "reverses_id"
    t.string "source_type"
    t.bigint "source_id"
    t.string "name"
    t.string "period_part"
    t.date "period_starts_on"
    t.jsonb "details", default: {}, null: false
    t.string "unit", null: false
    t.index ["account_id"], name: "index_ledger_engine_entries_on_account_id"
    t.index ["book_id"], name: "index_ledger_engine_entries_on_book_id"
    t.index ["from_account_id"], name: "index_ledger_engine_entries_on_from_account_id"
    t.index ["reverses_id"], name: "index_ledger_engine_entries_on_reverses_id_unique", unique: true
    t.index ["source_type", "source_id"], name: "index_ledger_engine_entries_on_source"
    t.index ["to_account_id"], name: "index_ledger_engine_entries_on_to_account_id"
    t.check_constraint "amount > 0::numeric", name: "ledger_engine_entries_amount_positive"
  end

  create_table "workers", force: :cascade do |t|
    t.string "name"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
  end

  add_foreign_key "ledger_engine_accounts", "ledger_engine_accounts", column: "refilled_from_id"
  add_foreign_key "ledger_engine_accounts", "ledger_engine_accounts", column: "remainder_account_id"
  add_foreign_key "ledger_engine_accounts", "ledger_engine_books", column: "book_id"
  add_foreign_key "ledger_engine_entries", "ledger_engine_accounts", column: "from_account_id"
  add_foreign_key "ledger_engine_entries", "ledger_engine_accounts", column: "to_account_id"
  add_foreign_key "ledger_engine_entries", "ledger_engine_accounts", column: ["from_account_id", "unit"], primary_key: ["id", "unit"], name: "fk_ledger_engine_entries_from_account_unit"
  add_foreign_key "ledger_engine_entries", "ledger_engine_accounts", column: ["to_account_id", "unit"], primary_key: ["id", "unit"], name: "fk_ledger_engine_entries_to_account_unit"
  add_foreign_key "ledger_engine_entries", "ledger_engine_books", column: "book_id"
  add_foreign_key "ledger_engine_entries", "ledger_engine_entries", column: "reverses_id"
end
