module LedgerEngine
  module Owned
    extend ActiveSupport::Concern

    included do
      default_scope { where(account_id: Current.account_id) }
    end
  end
end
