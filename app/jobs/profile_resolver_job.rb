# frozen_string_literal: true

require 'net/http'
require 'uri'
require 'json'

# ProfileResolverJob - Fetches and caches kind 0 metadata for Nostr profiles
# Runs in background to resolve profile information (name, picture, nip05, etc.)
#
# Features:
# - Uses nostrhttp.com's aggregated HTTP proxy for metadata
# - Caches metadata for 24 hours
# - Retry logic with backoff

class ProfileResolverJob < ApplicationJob
  queue_as :default

  API_BASE_URL = "https://nostrhttp.com"
  HTTP_TIMEOUT_SECONDS = 10
  
  def perform(pubkey)
    # Check cache first - only fetch if data is stale or missing
    profile = Profile.find_or_initialize_by(pubkey: pubkey)
    profile.npub ||= Profile.pubkey_to_npub(pubkey)
    
    if profile.metadata_fetched_at.present? && profile.metadata_fetched_at > 24.hours.ago
      Rails.logger.debug "[ProfileResolver] ✓ Using cached profile for #{pubkey[0..8]}..."
      return
    end
    
    Rails.logger.info "[ProfileResolver] Fetching metadata for #{pubkey[0..8]}..."
    
    # Fetch via HTTP aggregator
    metadata = fetch_metadata_via_http(pubkey)
    
    if metadata
      profile.assign_attributes(
        name: metadata['name'],
        display_name: metadata['display_name'],
        picture: metadata['picture'],
        nip05: metadata['nip05'],
        lud16: metadata['lud16'],
        about: metadata['about']
      )
      profile.metadata_fetched_at = Time.current
      profile.metadata_fetch_attempts = 0
      profile.save!
      
      Rails.logger.info "[ProfileResolver] ✓ Updated profile #{pubkey[0..8]} - #{profile.name || profile.display_name || 'unknown'}"
    else
      # Still save the profile even without metadata so we don't keep retrying immediately
      profile.save! if profile.new_record?
      profile.increment!(:metadata_fetch_attempts)
      Rails.logger.warn "[ProfileResolver] ✗ Failed to fetch metadata for #{pubkey[0..8]}"
    end
  rescue => e
    Rails.logger.error "[ProfileResolver] Error processing #{pubkey[0..8]}: #{e.class} - #{e.message}"
  end
  
  private
  
  def fetch_metadata_via_http(pubkey)
    uri = URI.join(API_BASE_URL + '/', pubkey)

    response = Net::HTTP.start(uri.host, uri.port, use_ssl: uri.scheme == 'https',
                               open_timeout: HTTP_TIMEOUT_SECONDS,
                               read_timeout: HTTP_TIMEOUT_SECONDS) do |http|
      http.get(uri.request_uri, { 'Accept' => 'application/json' })
    end

    unless response.is_a?(Net::HTTPSuccess)
      Rails.logger.warn "[ProfileResolver] HTTP #{response.code} for #{pubkey[0..8]}"
      return nil
    end

    parsed = JSON.parse(response.body)
    content_json = parsed.dig('profileEvent', 'content')
    content = content_json.present? ? JSON.parse(content_json) : {}
    Rails.logger.debug "[ProfileResolver] HTTP profile payload received for #{pubkey[0..8]}"

    {
      'name' => parsed['name'] || content['name'],
      'display_name' => parsed['display_name'] || content['display_name'] || content['displayName'],
      'picture' => parsed['image'] || content['picture'] || parsed['picture'],
      'nip05' => parsed['nip05'] || content['nip05'],
      'lud16' => parsed['lud16'] || content['lud16'],
      'about' => parsed['about'] || content['about']
    }
  rescue JSON::ParserError => e
    Rails.logger.error "[ProfileResolver] JSON parse error: #{e.message}"
    nil
  rescue Net::OpenTimeout, Net::ReadTimeout => e
    Rails.logger.warn "[ProfileResolver] HTTP timeout for #{pubkey[0..8]}: #{e.message}"
    nil
  rescue => e
    Rails.logger.error "[ProfileResolver] HTTP fetch failed: #{e.class} - #{e.message}"
    nil
  end
end
