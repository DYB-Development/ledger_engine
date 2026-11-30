module LedgerEngine
  class Account < ApplicationRecord
    include Owned

    belongs_to :book
  end
end
