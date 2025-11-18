# frozen_string_literal: true

# == Schema Information
#
# Table name: profiles
#
#  id                        :bigint           not null, primary key
#  pubkey                    :string(64)       not null
#  npub                      :string(64)       not null
#  name                      :string
#  display_name              :string
#  picture                   :string
#  nip05                     :string
#  lud16                     :string
#  about                     :text
#  metadata_fetched_at       :datetime
#  metadata_fetch_attempts   :integer          default(0)
#  total_sats_sent           :bigint           default(0), not null
#  total_zaps_sent           :integer          default(0), not null
#  last_zap_at               :datetime
#  first_zap_at              :datetime
#  created_at                :datetime         not null
#  updated_at                :datetime         not null
#

class Profile < ApplicationRecord
  has_many :zaps, foreign_key: :profile_id, dependent: :nullify
  
  validates :pubkey, presence: true, uniqueness: true, length: { is: 64 }
  validates :npub, presence: true, length: { maximum: 64 }
  
  scope :with_metadata, -> { where.not(metadata_fetched_at: nil) }
  scope :needs_metadata_refresh, -> {
    where("metadata_fetched_at IS NULL OR metadata_fetched_at < ?", 24.hours.ago)
      .where("metadata_fetch_attempts < ?", 5)
  }
  scope :active_zappers, -> { where("total_zaps_sent > 0").order(total_sats_sent: :desc) }
  
  # Leaderboard scopes with time ranges
  scope :top_zappers, ->(limit: 100, since: nil) {
    query = where("total_zaps_sent > 0")
    query = query.where("last_zap_at >= ?", since) if since
    query.order(total_sats_sent: :desc).limit(limit)
  }
  
  def display_name_or_fallback
    display_name.presence || name.presence || npub_short
  end
  
  def npub_short
    "#{npub[0..11]}...#{npub[-6..-1]}" if npub.present?
  end
  
  def sats_sent
    (total_sats_sent / 1000.0).round
  end
  
  def metadata_stale?
    metadata_fetched_at.nil? || metadata_fetched_at < 24.hours.ago
  end
  
  def can_fetch_metadata?
    metadata_fetch_attempts < 5
  end
  
  # Update stats from zaps (called after new zap ingestion)
  def recalculate_stats!
    stats = zaps.select(
      "COUNT(*) as zap_count",
      "COALESCE(SUM(amount_msat), 0) as total_msat",
      "MIN(paid_at) as first_zap",
      "MAX(paid_at) as last_zap"
    ).first
    
    update!(
      total_zaps_sent: stats.zap_count,
      total_sats_sent: stats.total_msat,
      first_zap_at: stats.first_zap,
      last_zap_at: stats.last_zap
    )
  end
  
  # Convert hex pubkey to npub (bech32)
  def self.pubkey_to_npub(hex_pubkey)
    # Simple implementation - in production use nostr gem
    "npub1#{hex_pubkey[0..58]}"
  end
  
  # Find or create profile from pubkey
  def self.from_pubkey(pubkey)
    return nil if pubkey.blank? || pubkey.length != 64
    
    find_or_create_by!(pubkey: pubkey) do |profile|
      profile.npub = pubkey_to_npub(pubkey)
      profile.total_sats_sent = 0
      profile.total_zaps_sent = 0
    end
  rescue ActiveRecord::RecordInvalid
    find_by(pubkey: pubkey)
  end
end

