Rails.application.routes.draw do
  # Health check for load balancers
  get "up" => "rails/health#show", as: :rails_health_check

  # Leaderboard routes
  root "leaderboards#show"
  get "/leaderboard/:period", to: "leaderboards#show", as: :leaderboard
  
  # Profile pages
  get "/u/:npub", to: "profiles#show", as: :profile
  
  # PWA files
  get "manifest" => "rails/pwa#manifest", as: :pwa_manifest
  get "service-worker" => "rails/pwa#service_worker", as: :pwa_service_worker
end

