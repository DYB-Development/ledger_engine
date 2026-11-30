module LedgerEngine
  class Book < ApplicationRecord
    include Owned

    has_many :accounts, dependent: :restrict_with_exception
    has_many :entries, dependent: :restrict_with_exception

    def self.current = find_or_create_by!(account_id: Current.account_id!)
  end
end
