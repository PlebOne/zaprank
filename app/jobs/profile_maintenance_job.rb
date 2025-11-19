class ProfileMaintenanceJob < ApplicationJob
  queue_as :default

  LIMIT_PER_RUN = 100

  def perform
    # Find profiles that need a metadata refresh
    # We limit the number per run to avoid flooding the queue and rate limits
    profiles_to_refresh = Profile.needs_metadata_refresh.limit(LIMIT_PER_RUN)
    
    count = profiles_to_refresh.count
    return if count.zero?
    
    Rails.logger.info "ProfileMaintenanceJob: Enqueuing refresh for #{count} profiles"
    
    profiles_to_refresh.find_each do |profile|
      ProfileResolverJob.perform_later(profile.pubkey)
    end
  end
end
