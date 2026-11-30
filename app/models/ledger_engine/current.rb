module LedgerEngine
  class Current < ActiveSupport::CurrentAttributes
    class NoAccount < StandardError
      def initialize = super("LedgerEngine was given no current account")
    end

    attribute :account_id

    def self.account_id! = account_id || raise(NoAccount)
  end
end
