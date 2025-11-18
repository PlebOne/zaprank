# frozen_string_literal: true

# == Schema Information
#
# Table name: zaps
#
#  id                :bigint           not null, primary key
#  event_id          :string(64)       not null, unique
#  zapper_pubkey     :string(64)       not null
#  recipient_pubkey  :string(64)       not null
#  amount_msat       :bigint           not null
#  bolt11            :text
#  description       :text
#  paid_at           :datetime         not null
#  paid_at_unix      :bigint           not null
#  created_at_unix   :integer
#  raw_event         :jsonb
#  profile_id        :bigint
#  created_at        :datetime         not null
#  updated_at        :datetime         not null
#

class Zap < ApplicationRecord
  belongs_to :profile, optional: true
  
  validates :event_id, presence: true, uniqueness: true, length: { is: 64 }
  validates :zapper_pubkey, presence: true, length: { is: 64 }
  validates :recipient_pubkey, presence: true, length: { is: 64 }
  validates :amount_msat, presence: true, numericality: { greater_than: 0 }
  validates :paid_at, presence: true
  validates :paid_at_unix, presence: true
  
  before_validation :set_paid_at_unix, if: -> { paid_at.present? && paid_at_unix.blank? }
  after_create :update_profile_stats
  
  scope :recent, -> { order(paid_at: :desc) }
  scope :by_zapper, ->(pubkey) { where(zapper_pubkey: pubkey) }
  scope :by_recipient, ->(pubkey) { where(recipient_pubkey: pubkey) }
  scope :since, ->(time) { where("paid_at >= ?", time) }
  scope :large_zaps, ->(min_sats = 1000) { where("amount_msat >= ?", min_sats * 1000) }
  
  # Leaderboard query - optimized with TimescaleDB
  def self.leaderboard(time_range: :all_time, limit: 100)
    query = select("zapper_pubkey, COUNT(*) as zap_count, SUM(amount_msat) as total_msat")
      .group(:zapper_pubkey)
      .order("total_msat DESC")
      .limit(limit)
    
    case time_range
    when :day, :"24h"
      query = query.where("paid_at >= ?", 24.hours.ago)
    when :week, :"7d"
      query = query.where("paid_at >= ?", 7.days.ago)
    when :month, :"30d"
      query = query.where("paid_at >= ?", 30.days.ago)
    end
    
    query
  end
  
  # Daily aggregates for charts
  def self.daily_totals_for_zapper(pubkey, days: 30)
    where(zapper_pubkey: pubkey)
      .where("paid_at >= ?", days.days.ago)
      .group("DATE(paid_at)")
      .select("DATE(paid_at) as date, COUNT(*) as count, SUM(amount_msat) as total_msat")
      .order("date ASC")
  end
  
  def sats
    (amount_msat / 1000.0).round
  end
  
  def zapper_npub
    @zapper_npub ||= Profile.pubkey_to_npub(zapper_pubkey)
  end
  
  def recipient_npub
    @recipient_npub ||= Profile.pubkey_to_npub(recipient_pubkey)
  end
  
  private
  
  def set_paid_at_unix
    self.paid_at_unix = paid_at.to_i
  end
  
  def update_profile_stats
    # Async job to update profile stats
    profile = Profile.from_pubkey(zapper_pubkey)
    return unless profile
    
    # Quick increment (for realtime updates)
    profile.increment!(:total_zaps_sent)
    profile.increment!(:total_sats_sent, amount_msat)
    profile.update_columns(
      last_zap_at: paid_at,
      first_zap_at: profile.first_zap_at || paid_at
    )
  end
end
