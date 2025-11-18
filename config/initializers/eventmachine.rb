# frozen_string_literal: true

# EventMachine configuration for WebSocket connections
# This allows Rails to coexist with EventMachine-based WebSocket clients

require 'eventmachine'

# Ensure EventMachine is available but not started automatically
# Jobs that use WebSockets will start their own EM.run loops

Rails.logger.info "EventMachine loaded for WebSocket support"
