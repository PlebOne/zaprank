# frozen_string_literal: true

# ProfileResolverJob - Fetches and caches kind 0 metadata for Nostr profiles
# Runs in background to resolve profile information (name, picture, nip05, etc.)
#
# Features:
# - Fetches kind 0 events from relays
# - Caches metadata for 24 hours
# - Retry logic with backoff
# - Rate limiting to avoid relay abuse

class ProfileResolverJob < ApplicationJob
  queue_as :default
  
  METADATA_RELAYS = [
    "wss://relay.damus.io",
    "wss://relay.primal.net",
    "wss://nos.lol",
    "wss://relay.nostr.band",
    "wss://purplepag.es"
  ].freeze
  
  TIMEOUT_SECONDS = 10
  
  def perform(pubkey)
    profile = Profile.find_by(pubkey: pubkey)
    return unless profile
    
    # Skip if metadata is fresh or too many failures
    return unless profile.metadata_stale? && profile.can_fetch_metadata?
    
    Rails.logger.info "[ProfileResolver] Fetching metadata for #{pubkey[0..8]}..."
    
    metadata = fetch_metadata(pubkey)
    
    if metadata
      update_profile_metadata(profile, metadata)
      Rails.logger.info "[ProfileResolver] ✓ Updated metadata for #{profile.display_name_or_fallback}"
    else
      profile.increment!(:metadata_fetch_attempts)
      Rails.logger.warn "[ProfileResolver] ✗ Failed to fetch metadata for #{pubkey[0..8]}"
    end
    
  rescue => e
    Rails.logger.error "[ProfileResolver] Error resolving #{pubkey}: #{e.message}"
    profile&.increment!(:metadata_fetch_attempts)
  end
  
  private
  
  def fetch_metadata(pubkey)
    metadata = nil
    completed = false
    
    EM.run do
      # Set timeout
      EM.add_timer(TIMEOUT_SECONDS) do
        EM.stop unless completed
      end
      
      # Try first available relay
      relay_url = METADATA_RELAYS.sample
      
      ws = Faye::WebSocket::Client.new(relay_url)
      
      ws.on :open do
        # Request kind 0 metadata for this pubkey
        subscription = [
          "REQ",
          "profile_#{SecureRandom.hex(4)}",
          {
            "kinds" => [0],
            "authors" => [pubkey],
            "limit" => 1
          }
        ]
        
        ws.send(Oj.dump(subscription, mode: :compat))
      end
      
      ws.on :message do |event|
        message = Oj.load(event.data)
        
        if message[0] == "EVENT" && message[2]["kind"] == 0
          # Parse metadata content
          content = Oj.load(message[2]["content"])
          metadata = content if content.is_a?(Hash)
          completed = true
          ws.close
          EM.stop
        elsif message[0] == "EOSE"
          # End of stored events - no metadata found
          completed = true
          ws.close
          EM.stop
        end
      end
      
      ws.on :close do
        EM.stop
      end
      
      ws.on :error do |error|
        Rails.logger.error "[ProfileResolver] WebSocket error: #{error.message}"
        EM.stop
      end
    end
    
    metadata
  rescue => e
    Rails.logger.error "[ProfileResolver] Failed to fetch metadata: #{e.message}"
    nil
  end
  
  def update_profile_metadata(profile, metadata)
    profile.update!(
      name: metadata["name"]&.truncate(255),
      display_name: metadata["display_name"]&.truncate(255),
      picture: metadata["picture"]&.truncate(255),
      nip05: metadata["nip05"]&.truncate(255),
      lud16: metadata["lud16"]&.truncate(255),
      about: metadata["about"]&.truncate(1000),
      metadata_fetched_at: Time.current,
      metadata_fetch_attempts: 0
    )
  end
end
