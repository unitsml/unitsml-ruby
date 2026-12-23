# frozen_string_literal: true

module Unitsml
  module Unitsdb
    # The UnitsML register's database model; loading is the parent
    # unitsdb-ruby loader's (`Unitsdb::Database.from_db`).
    class Database < ::Unitsdb::Database
    end
  end
end
