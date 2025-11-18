# frozen_string_literal: true

class EnableTimescaledb < ActiveRecord::Migration[8.0]
  def up
    # Enable TimescaleDB extension for time-series optimization
    execute "CREATE EXTENSION IF NOT EXISTS timescaledb CASCADE;"
  end

  def down
    execute "DROP EXTENSION IF EXISTS timescaledb CASCADE;"
  end
end
