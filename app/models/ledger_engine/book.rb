module LedgerEngine
  class Book < ApplicationRecord
    include Owned

    def self.current = find_or_create_by!(account_id: Current.account_id)
  end
end
