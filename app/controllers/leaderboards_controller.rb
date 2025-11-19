# frozen_string_literal: true

class LeaderboardsController < ApplicationController
  # GET /
  # GET /leaderboard/:period
  def show
    @period = params[:period]&.to_sym || :all_time
    @period = :all_time unless [:all_time, :"30d", :"7d", :"24h"].include?(@period)
    
    # Cache leaderboard data for 30 seconds
    cache_key = "leaderboard_#{@period}_#{Time.current.to_i / 30}"
    
    @zappers = Rails.cache.fetch(cache_key, expires_in: 30.seconds) do
      # Fetch top 100 zappers for the period
      leaderboard_data = fetch_leaderboard(@period)
      
      # Eagerly load all profiles in one query
      pubkeys = leaderboard_data.map(&:zapper_pubkey)
      profiles_map = Profile.where(pubkey: pubkeys).index_by(&:pubkey)
      
      # Transform into profiles with stats
      leaderboard_data.map do |entry|
        profile = profiles_map[entry.zapper_pubkey] || Profile.new(
          pubkey: entry.zapper_pubkey,
          npub: Profile.pubkey_to_npub(entry.zapper_pubkey)
        )
        
        OpenStruct.new(
          profile: profile,
          pubkey: entry.zapper_pubkey,
          npub: profile.npub || Profile.pubkey_to_npub(entry.zapper_pubkey),
          display_name: profile.display_name_or_fallback,
          picture: profile.picture,
          zap_count: entry.zap_count,
          total_sats: (entry.total_msat / 1000.0).round,
          total_msat: entry.total_msat
        )
      end
    end
    
    # Stream updates every 15 seconds
    respond_to do |format|
      format.html
      format.turbo_stream do
        render turbo_stream: turbo_stream.replace(
          "leaderboard",
          partial: "leaderboards/table",
          locals: { zappers: @zappers, period: @period }
        )
      end
    end
  end
  
  private
  
  def fetch_leaderboard(period)
    Zap.leaderboard(time_range: period, limit: 100)
  end
end
