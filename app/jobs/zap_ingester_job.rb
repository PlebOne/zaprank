# frozen_string_literal: true

# ZapIngesterJob - Persistent job that connects to Nostr relays and ingests zap receipts (kind 9735)
# This job runs 24/7 and auto-reconnects on failure
#
# Features:
# - Connects to 30+ high-coverage relays
# - Subscribes to kind 9735 (zap receipts) in real-time
# - Parses bolt11 invoices for exact amounts
# - Extracts zapper pubkey from description (zap request)
# - Idempotent - won't create duplicates
# - Auto-reconnects on disconnect
# - Backfills last 10 minutes on restart

class ZapIngesterJob < ApplicationJob
  queue_as :default
  
  # High-coverage Nostr relays (Nov 2025)
  RELAYS = [
    "wss://relay.damus.io",
    "wss://relay.primal.net",
    "wss://nos.lol",
    "wss://relay.nostr.band",
    "wss://nostr.wine",
    "wss://relay.snort.social",
    "wss://nostr-pub.wellorder.net",
    "wss://relay.current.fyi",
    "wss://nostr.mom",
    "wss://relay.orangepill.dev",
    "wss://eden.nostr.land",
    "wss://nostr.fmt.wiz.biz",
    "wss://relay.nostr.info",
    "wss://offchain.pub",
    "wss://nostr.bitcoiner.social",
    "wss://relay.nostrati.com",
    "wss://relay.nos.social",
    "wss://purplepag.es",
    "wss://relay.mutinywallet.com",
    "wss://relay.siamstr.com"
  ].freeze
  
  # Maximum retries before giving up on a relay
  MAX_RELAY_FAILURES = 5
  
  # Backfill window on startup (1 hour to catch recent missed zaps)
  BACKFILL_SECONDS = 1.hour.to_i
  
  def perform
    Rails.logger.info "[ZapIngester] Starting zap ingestion from #{RELAYS.count} relays..."
    
    @running = true
    @relay_failures = Hash.new(0)
    @last_event_times = {}
    @threads = []
    
    # Trap signals for graceful shutdown
    setup_signal_handlers
    
    # Connect to all relays concurrently
    RELAYS.each do |relay_url|
      next if @relay_failures[relay_url] >= MAX_RELAY_FAILURES
      
      @threads << Thread.new do
        connect_to_relay(relay_url)
      end
    end
    
    # Wait for all threads
    @threads.each(&:join)
    
    Rails.logger.info "[ZapIngester] Stopped gracefully"
  rescue => e
    Rails.logger.error "[ZapIngester] Fatal error: #{e.class} - #{e.message}"
    Rails.logger.error e.backtrace.first(10).join("\n")
    
    # Restart job after brief delay
    sleep 5
    ZapIngesterJob.perform_later if @running
  end
  
  private
  
  def setup_signal_handlers
    Signal.trap("TERM") { graceful_shutdown }
    Signal.trap("INT") { graceful_shutdown }
  end
  
  def graceful_shutdown
    Rails.logger.info "[ZapIngester] Shutting down gracefully..."
    @running = false
  end
  
  def connect_to_relay(relay_url)
    Rails.logger.info "[ZapIngester] Connecting to #{relay_url}..."
    
    EM.run do
      ws = Faye::WebSocket::Client.new(relay_url)
      
      ws.on :open do |event|
        Rails.logger.info "[ZapIngester] ✓ Connected to #{relay_url}"
        @relay_failures[relay_url] = 0
        subscribe_to_zaps(ws, relay_url)
      end
      
      ws.on :message do |event|
        handle_message(event.data, relay_url)
      end
      
      ws.on :close do |event|
        Rails.logger.warn "[ZapIngester] ✗ Disconnected from #{relay_url}: #{event.code} - #{event.reason}"
        @relay_failures[relay_url] += 1
        
        # Reconnect after delay if still running
        if @running && @relay_failures[relay_url] < MAX_RELAY_FAILURES
          EM.add_timer(5) { connect_to_relay(relay_url) }
        else
          EM.stop
        end
      end
      
      ws.on :error do |event|
        Rails.logger.error "[ZapIngester] Error on #{relay_url}: #{event.message}"
      end
    end
  rescue => e
    Rails.logger.error "[ZapIngester] Failed to connect to #{relay_url}: #{e.message}"
    @relay_failures[relay_url] += 1
  end
  
  def subscribe_to_zaps(ws, relay_url)
    # Create subscription for kind 9735 (zap receipts)
    # Include backfill for last 10 minutes
    since_timestamp = (Time.current - BACKFILL_SECONDS.seconds).to_i
    
    subscription = [
      "REQ",
      "zaps_#{SecureRandom.hex(4)}",
      {
        "kinds" => [9735],
        "since" => since_timestamp
      }
    ]
    
    ws.send(Oj.dump(subscription, mode: :compat))
    Rails.logger.info "[ZapIngester] Subscribed to zaps on #{relay_url} (since: #{since_timestamp})"
  end
  
  def handle_message(data, relay_url)
    message = Oj.load(data)
    return unless message.is_a?(Array)
    
    case message[0]
    when "EVENT"
      handle_event(message[2], relay_url)
    when "EOSE"
      Rails.logger.debug "[ZapIngester] End of stored events from #{relay_url}"
    when "NOTICE"
      Rails.logger.warn "[ZapIngester] Notice from #{relay_url}: #{message[1]}"
    end
  rescue Oj::ParseError => e
    Rails.logger.error "[ZapIngester] Failed to parse message: #{e.message}"
  end
  
  def handle_event(event, relay_url)
    return unless event["kind"] == 9735
    
    event_id = event["id"]
    return if Zap.exists?(event_id: event_id) # Idempotency
    
    # Extract data from zap receipt
    zap_data = extract_zap_data(event)
    return unless zap_data
    
    # Create zap record
    zap = Zap.create!(
      event_id: event_id,
      zapper_pubkey: zap_data[:zapper_pubkey],
      recipient_pubkey: zap_data[:recipient_pubkey],
      amount_msat: zap_data[:amount_msat],
      bolt11: zap_data[:bolt11],
      description: zap_data[:description],
      paid_at: Time.at(event["created_at"]),
      paid_at_unix: event["created_at"],
      created_at_unix: event["created_at"],
      raw_event: event
    )
    
    Rails.logger.info "[ZapIngester] ⚡ Zap ingested: #{zap.sats} sats from #{zap.zapper_pubkey[0..8]}... (#{relay_url})"
    
    # Queue profile metadata fetch if needed
    ProfileResolverJob.perform_later(zap_data[:zapper_pubkey])
    
  rescue ActiveRecord::RecordInvalid => e
    Rails.logger.debug "[ZapIngester] Duplicate or invalid zap #{event_id}: #{e.message}"
  rescue => e
    Rails.logger.error "[ZapIngester] Failed to process zap #{event_id}: #{e.class} - #{e.message}"
  end
  
  def extract_zap_data(event)
    tags = event["tags"] || []
    
    # Find bolt11 tag
    bolt11_tag = tags.find { |t| t[0] == "bolt11" }
    return nil unless bolt11_tag
    
    bolt11 = bolt11_tag[1]
    
    # Decode bolt11 to get amount
    amount_msat = decode_bolt11_amount(bolt11)
    return nil unless amount_msat && amount_msat > 0
    
    # Find description tag (contains zap request)
    description_tag = tags.find { |t| t[0] == "description" }
    return nil unless description_tag
    
    description = description_tag[1]
    
    # Parse zap request to get zapper pubkey
    zapper_pubkey = extract_zapper_pubkey(description)
    return nil unless zapper_pubkey
    
    # Find recipient (p tag)
    p_tag = tags.find { |t| t[0] == "p" }
    recipient_pubkey = p_tag ? p_tag[1] : event["pubkey"]
    
    {
      zapper_pubkey: zapper_pubkey,
      recipient_pubkey: recipient_pubkey,
      amount_msat: amount_msat,
      bolt11: bolt11,
      description: description
    }
  end
  
  def decode_bolt11_amount(bolt11)
    # Simple bolt11 decoder for amount extraction
    # Format: ln[network][amount][multiplier]...
    # Example: lnbc10u1... means 10 micro-BTC (1000 sats)
    
    return nil unless bolt11.start_with?("ln")
    
    # Remove "ln" prefix and network prefix (bc, tb, etc.)
    invoice = bolt11[2..-1]
    invoice = invoice.sub(/^(bc|tb|bcrt|sb)/, "")
    
    # Extract amount part (digits + optional multiplier)
    match = invoice.match(/^(\d+)(m|u|n|p)?/)
    return nil unless match
    
    amount = match[1].to_i
    multiplier = match[2]
    
    # Convert to millisatoshis based on multiplier
    case multiplier
    when "m" # milli-BTC (0.001 BTC)
      amount * 100_000_000
    when "u" # micro-BTC (0.000001 BTC) - 100 sats
      amount * 100_000
    when "n" # nano-BTC (0.000000001 BTC) - 0.1 sats
      amount * 100
    when "p" # pico-BTC (0.000000000001 BTC) - 0.0001 sats
      (amount * 0.1).round
    else # whole BTC
      amount * 100_000_000_000
    end
  rescue => e
    Rails.logger.error "[ZapIngester] Failed to decode bolt11 amount: #{e.message}"
    nil
  end
  
  def extract_zapper_pubkey(description)
    # Description contains a serialized kind 9734 zap request
    zap_request = Oj.load(description)
    return nil unless zap_request.is_a?(Hash)
    
    # Zapper is the pubkey of the zap request event
    zap_request["pubkey"]
  rescue Oj::ParseError
    nil
  end
end
