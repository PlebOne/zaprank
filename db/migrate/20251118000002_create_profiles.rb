# frozen_string_literal: true

class CreateProfiles < ActiveRecord::Migration[8.0]
  def change
    create_table :profiles do |t|
      t.string :pubkey, null: false, limit: 64, index: { unique: true }
      t.string :npub, null: false, limit: 64, index: true
      
      # Kind 0 metadata cached fields
      t.string :name
      t.string :display_name
      t.string :picture
      t.string :nip05
      t.string :lud16
      t.text :about
      
      # Metadata freshness tracking
      t.datetime :metadata_fetched_at
      t.integer :metadata_fetch_attempts, default: 0
      
      # Stats (denormalized for performance)
      t.bigint :total_sats_sent, default: 0, null: false
      t.integer :total_zaps_sent, default: 0, null: false
      t.datetime :last_zap_at
      t.datetime :first_zap_at

      t.timestamps
    end

    add_index :profiles, :total_sats_sent
    add_index :profiles, :last_zap_at
    add_index :profiles, :metadata_fetched_at
  end
end
