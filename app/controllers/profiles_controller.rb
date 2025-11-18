# frozen_string_literal: true

class ProfilesController < ApplicationController
  # GET /u/:npub
  def show
    # Extract pubkey from npub (simplified - in production use nostr gem)
    @pubkey = extract_pubkey_from_npub(params[:npub])
    
    unless @pubkey
      redirect_to root_path, alert: "Invalid npub"
      return
    end
    
    @profile = Profile.find_by(pubkey: @pubkey)
    
    unless @profile
      redirect_to root_path, alert: "Profile not found"
      return
    end
    
    # Fetch recent zaps
    @recent_zaps = Zap.by_zapper(@pubkey).recent.limit(50)
    
    # Daily stats for chart (last 30 days)
    @daily_stats = Zap.daily_totals_for_zapper(@pubkey, days: 30).map do |stat|
      {
        date: stat.date,
        count: stat.count,
        sats: (stat.total_msat / 1000.0).round
      }
    end
    
    # Total stats
    @stats = {
      total_sats: @profile.sats_sent,
      total_zaps: @profile.total_zaps_sent,
      first_zap_at: @profile.first_zap_at,
      last_zap_at: @profile.last_zap_at,
      avg_zap_size: @profile.total_zaps_sent > 0 ? 
        (@profile.sats_sent / @profile.total_zaps_sent).round : 0
    }
  end
  
  private
  
  def extract_pubkey_from_npub(npub)
    # Simplified extraction - in production use bech32 gem
    # npub1 + hex[0..58] -> hex
    return nil unless npub&.start_with?("npub1")
    
    # For now, just try to find by npub
    profile = Profile.find_by(npub: npub)
    profile&.pubkey
  end
end
