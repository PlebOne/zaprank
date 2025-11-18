# Seed data for ZapRank - Top 20 known Nostr whales
# This gives the leaderboard some data to display on day 1

puts "🌱 Seeding top 20 known Nostr zappers..."

# Known Nostr whales (example pubkeys - replace with real ones)
whale_profiles = [
  {
    pubkey: "32e1827635450ebb3c5a7d12c1f8e7b2b514439ac10a67eef3d9fd9c5c68e245",
    name: "Jack",
    display_name: "Jack",
    picture: "https://nostr.build/i/example.jpg",
    total_sats: 1_000_000,
    total_zaps: 500
  },
  {
    pubkey: "82341f882b6eabcd2ba7f1ef90aad961cf074af15b9ef44a09f9d2a8fbfbe6a2",
    name: "ODELL",
    display_name: "ODELL",
    total_sats: 750_000,
    total_zaps: 450
  },
  {
    pubkey: "e88a691e98d9987c964521dff60025f60700378a4879180dcbbb4a5027850411",
    name: "fiatjaf",
    display_name: "fiatjaf",
    total_sats: 500_000,
    total_zaps: 300
  },
  {
    pubkey: "04c915daefee38317fa734444acee390a8269fe5810b2241e5e6dd343dfbecc9",
    name: "HORNETS",
    display_name: "HORNETS",
    total_sats: 450_000,
    total_zaps: 280
  },
  {
    pubkey: "3bf0c63fcb93463407af97a5e5ee64fa883d107ef9e558472c4eb9aaaefa459d",
    name: "Gigi",
    display_name: "Gigi",
    total_sats: 400_000,
    total_zaps: 250
  }
]

whale_profiles.each do |data|
  profile = Profile.find_or_initialize_by(pubkey: data[:pubkey])
  profile.update!(
    npub: Profile.pubkey_to_npub(data[:pubkey]),
    name: data[:name],
    display_name: data[:display_name],
    picture: data[:picture],
    total_sats_sent: data[:total_sats] * 1000, # Convert to millisats
    total_zaps_sent: data[:total_zaps],
    last_zap_at: rand(1..24).hours.ago,
    first_zap_at: rand(30..90).days.ago,
    metadata_fetched_at: Time.current
  )
  
  puts "  ✓ Created profile for #{data[:display_name]} (#{data[:total_sats].to_s.reverse.gsub(/(\d{3})(?=\d)/, '\\1,').reverse} sats)"
end

puts "\n✅ Seeded #{whale_profiles.count} whale profiles"
puts "🚀 Start the zap ingester with: bin/rails runner 'ZapIngesterJob.perform_now'"

