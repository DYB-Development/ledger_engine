module LedgerEngine
  class Current < ActiveSupport::CurrentAttributes
    attribute :account_id
  end
end
