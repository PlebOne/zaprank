# frozen_string_literal: true

namespace :zaprank do
  desc "Start the zap ingester job"
  task start_ingester: :environment do
    puts "🚀 Starting Zap Ingester..."
    puts "📡 Connecting to #{ZapIngesterJob::RELAYS.count} relays..."
    puts "⚡ Listening for kind 9735 (zap receipts)..."
    puts ""
    puts "Press Ctrl+C to stop"
    puts ""
    
    ZapIngesterJob.perform_now
  end
  
  desc "Seed database with sample whale profiles"
  task seed_whales: :environment do
    puts "🐋 Seeding whale profiles..."
    Rails.application.load_seed
  end
  
  desc "Recalculate profile stats from zaps"
  task recalculate_stats: :environment do
    puts "📊 Recalculating profile stats..."
    
    Profile.find_each do |profile|
      profile.recalculate_stats!
      print "."
    end
    
    puts "\n✅ Done! Updated #{Profile.count} profiles"
  end
  
  desc "Fetch missing profile metadata"
  task fetch_metadata: :environment do
    puts "🔍 Fetching missing profile metadata..."
    
    profiles = Profile.needs_metadata_refresh.limit(100)
    puts "Found #{profiles.count} profiles needing metadata..."
    
    profiles.each do |profile|
      ProfileResolverJob.perform_later(profile.pubkey)
      print "."
    end
    
    puts "\n✅ Queued #{profiles.count} metadata fetch jobs"
  end
  
  desc "Show database statistics"
  task stats: :environment do
    puts "\n📊 ZapRank Database Statistics"
    puts "=" * 50
    puts ""
    
    total_zaps = Zap.count
    total_profiles = Profile.count
    total_sats = Zap.sum(:amount_msat) / 1000
    
    puts "Total Zaps:     #{total_zaps.to_s.reverse.gsub(/(\d{3})(?=\d)/, '\\1,').reverse}"
    puts "Total Profiles: #{total_profiles.to_s.reverse.gsub(/(\d{3})(?=\d)/, '\\1,').reverse}"
    puts "Total Sats:     #{total_sats.to_s.reverse.gsub(/(\d{3})(?=\d)/, '\\1,').reverse}"
    puts ""
    
    if total_zaps > 0
      avg_zap = (total_sats / total_zaps.to_f).round
      puts "Average Zap:    #{avg_zap} sats"
      puts "Oldest Zap:     #{Zap.order(:paid_at).first&.paid_at}"
      puts "Newest Zap:     #{Zap.order(:paid_at).last&.paid_at}"
    end
    
    puts ""
    puts "Top 10 Zappers (All Time):"
    puts "-" * 50
    
    Zap.leaderboard(limit: 10).each_with_index do |entry, index|
      profile = Profile.find_by(pubkey: entry.zapper_pubkey)
      name = profile&.display_name_or_fallback || entry.zapper_pubkey[0..8]
      sats = (entry.total_msat / 1000.0).round
      
      puts "#{(index + 1).to_s.rjust(2)}. #{name.ljust(20)} #{sats.to_s.reverse.gsub(/(\d{3})(?=\d)/, '\\1,').reverse.rjust(12)} sats"
    end
    
    puts ""
  end
end
