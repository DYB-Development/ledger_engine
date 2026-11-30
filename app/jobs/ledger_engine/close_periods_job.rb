module LedgerEngine
  class ClosePeriodsJob < ApplicationJob
    def perform
      Book.unscoped.pluck(:account_id).each do |account_id|
        Current.set(account_id: account_id) do
          Account.where.not(allowance: nil).find_each(&:refill_and_close!)
        end
      end
    end
  end
end
