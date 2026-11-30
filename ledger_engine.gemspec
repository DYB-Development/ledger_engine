require_relative "lib/ledger_engine/version"

Gem::Specification.new do |spec|
  spec.name        = "ledger_engine"
  spec.version     = LedgerEngine::VERSION
  spec.authors     = [ "tylercschneider" ]
  spec.email       = [ "tylercschneider@gmail.com" ]
  spec.homepage    = "https://github.com/DYB-Development/ledger_engine"
  spec.summary     = "Double-entry books of accounts and entries for Rails apps"
  spec.description = "LedgerEngine keeps one book per owner of accounts in a unit and entries that move a positive amount from one account to another, never edited and only reversed, with accounts refilled and closed each period. It runs on PostgreSQL."
  spec.license     = "MIT"

  spec.required_ruby_version = ">= 3.2.0"

  spec.metadata["allowed_push_host"] = "https://rubygems.org"

  spec.metadata["homepage_uri"] = spec.homepage
  spec.metadata["source_code_uri"] = spec.homepage
  spec.metadata["changelog_uri"] = "https://github.com/DYB-Development/ledger_engine/blob/main/CHANGELOG.md"
  spec.metadata["bug_tracker_uri"] = "https://github.com/DYB-Development/ledger_engine/issues"
  spec.metadata["documentation_uri"] = "https://github.com/DYB-Development/ledger_engine#readme"

  spec.files = Dir.chdir(File.expand_path(__dir__)) do
    Dir["{app,config,db,lib}/**/*", "MIT-LICENSE", "Rakefile", "README.md", "CHANGELOG.md"]
  end

  spec.add_dependency "rails", ">= 7.1.6", "< 9"
end
