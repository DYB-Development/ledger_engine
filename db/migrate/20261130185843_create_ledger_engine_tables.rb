class CreateLedgerEngineTables < ActiveRecord::Migration[7.1]
  def change
    create_table :ledger_engine_books do |t|
      t.bigint :account_id, null: false, index: { unique: true }
      t.timestamps
    end

    create_table :ledger_engine_accounts do |t|
      t.bigint :account_id, null: false, index: true
      t.references :book, null: false, foreign_key: { to_table: :ledger_engine_books }
      t.string :name, null: false
      t.string :unit, null: false
      t.timestamps
      t.references :holder, polymorphic: true
      t.decimal :allowance, precision: 16, scale: 4
      t.string :period_length
      t.string :time_zone
      t.date :periods_start_on
      t.references :remainder_account, foreign_key: { to_table: :ledger_engine_accounts }
      t.references :refilled_from, foreign_key: { to_table: :ledger_engine_accounts }
      t.index [ :id, :unit ], unique: true
    end

    create_table :ledger_engine_entries do |t|
      t.bigint :account_id, null: false, index: true
      t.references :book, null: false, foreign_key: { to_table: :ledger_engine_books }
      t.references :from_account, null: false, foreign_key: { to_table: :ledger_engine_accounts }
      t.references :to_account, null: false, foreign_key: { to_table: :ledger_engine_accounts }
      t.decimal :amount, precision: 16, scale: 4, null: false
      t.date :on, null: false
      t.timestamps
      t.references :reverses, foreign_key: { to_table: :ledger_engine_entries }, index: { unique: true, name: "index_ledger_engine_entries_on_reverses_id_unique" }
      t.references :source, polymorphic: true
      t.string :name
      t.string :period_part
      t.date :period_starts_on
      t.jsonb :details, null: false, default: {}
      t.string :unit, null: false
      t.check_constraint "amount > 0", name: "ledger_engine_entries_amount_positive"
    end

    add_foreign_key :ledger_engine_entries, :ledger_engine_accounts, column: [ :from_account_id, :unit ], primary_key: [ :id, :unit ], name: "fk_ledger_engine_entries_from_account_unit"
    add_foreign_key :ledger_engine_entries, :ledger_engine_accounts, column: [ :to_account_id, :unit ], primary_key: [ :id, :unit ], name: "fk_ledger_engine_entries_to_account_unit"
  end
end
