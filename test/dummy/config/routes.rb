Rails.application.routes.draw do
  mount LedgerEngine::Engine => "/ledger_engine"
end
