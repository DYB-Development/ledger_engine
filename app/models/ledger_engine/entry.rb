module LedgerEngine
  class Entry < ApplicationRecord
    include Owned

    belongs_to :book
    belongs_to :from_account, class_name: "LedgerEngine::Account"
    belongs_to :to_account, class_name: "LedgerEngine::Account"

    before_validation { self.unit = from_account&.unit }
  end
end
