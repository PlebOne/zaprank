# frozen_string_literal: true

class CreateZaps < ActiveRecord::Migration[8.0]
  def change
    create_table :zaps, id: false do |t|
      # Composite primary key with partitioning column
      t.bigint :id, null: false
      
      # Nostr event identifiers
      t.string :event_id, null: false, limit: 64
      t.string :zapper_pubkey, null: false, limit: 64
      t.string :recipient_pubkey, null: false, limit: 64
      
      # Amount in millisatoshis (exact from bolt11)
      t.bigint :amount_msat, null: false
      
      # Invoice data
      t.text :bolt11
      t.text :description # Serialized zap request
      
      # Timing - critical for time-series queries
      t.datetime :paid_at, null: false
      t.bigint :paid_at_unix, null: false # Unix timestamp for faster queries
      
      # Event metadata
      t.integer :created_at_unix
      t.jsonb :raw_event # Full event for debugging
      
      # Foreign key (optional, for eager loading)
      t.bigint :profile_id, index: true

      t.timestamps
    end
    
    # Add composite primary key including partitioning column
    execute "ALTER TABLE zaps ADD PRIMARY KEY (id, paid_at);"
    execute "CREATE SEQUENCE IF NOT EXISTS zaps_id_seq;"
    execute "ALTER TABLE zaps ALTER COLUMN id SET DEFAULT nextval('zaps_id_seq');"
    execute "ALTER SEQUENCE zaps_id_seq OWNED BY zaps.id;"

    # Standard indexes for queries
    add_index :zaps, [:event_id, :paid_at], unique: true
    add_index :zaps, :zapper_pubkey
    add_index :zaps, :recipient_pubkey
    add_index :zaps, :paid_at
    add_index :zaps, :paid_at_unix
    add_index :zaps, [:zapper_pubkey, :paid_at]
    add_index :zaps, :amount_msat
    
    # Convert to TimescaleDB hypertable for time-series optimization
    # This must run AFTER the table is created
    reversible do |dir|
      dir.up do
        # Create hypertable partitioned by paid_at with 7-day chunks
        execute <<-SQL
          SELECT create_hypertable(
            'zaps',
            'paid_at',
            chunk_time_interval => INTERVAL '7 days',
            if_not_exists => TRUE
          );
        SQL
        
        # Create continuous aggregate for leaderboard queries
        execute <<-SQL
          CREATE MATERIALIZED VIEW IF NOT EXISTS zap_leaderboard_hourly
          WITH (timescaledb.continuous) AS
          SELECT
            time_bucket('1 hour'::interval, paid_at) AS bucket,
            zapper_pubkey,
            COUNT(*) AS zap_count,
            SUM(amount_msat) AS total_msat
          FROM zaps
          GROUP BY bucket, zapper_pubkey
          WITH NO DATA;
        SQL
        
        # Add refresh policy to keep aggregate up to date
        execute <<-SQL
          SELECT add_continuous_aggregate_policy(
            'zap_leaderboard_hourly',
            start_offset => INTERVAL '3 hours',
            end_offset => INTERVAL '1 hour',
            schedule_interval => INTERVAL '1 hour',
            if_not_exists => TRUE
          );
        SQL
      end
      
      dir.down do
        execute "DROP MATERIALIZED VIEW IF EXISTS zap_leaderboard_hourly CASCADE;"
      end
    end
  end
end
