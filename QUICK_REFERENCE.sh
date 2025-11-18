#!/bin/bash
# ZapRank Quick Reference Card
# ==========================

# 🚀 DEVELOPMENT
# --------------
bundle install                               # Install dependencies
bin/rails db:create db:migrate db:seed     # Setup database
bin/dev                                     # Start Rails server (http://localhost:3000)
bin/rails zaprank:start_ingester           # Start zap ingestion (separate terminal)

# 📊 STATS & MONITORING
# ---------------------
bin/rails zaprank:stats                     # Show database statistics
bin/rails zaprank:recalculate_stats        # Recalculate profile stats
bin/rails zaprank:fetch_metadata           # Fetch missing profile metadata
bin/rails console                          # Rails console
tail -f log/development.log                # View logs

# 🐳 DOCKER (PRODUCTION)
# ----------------------
docker-compose up -d                        # Start all services
docker-compose ps                           # Check status
docker-compose logs -f app                  # View app logs
docker-compose logs -f worker               # View worker logs
docker-compose exec app bin/rails console  # Rails console in container
docker-compose restart                      # Restart all services
docker-compose down                         # Stop all services

# 📦 DATABASE
# -----------
bin/rails db:migrate                        # Run migrations
bin/rails db:seed                           # Seed database
bin/rails db:reset                          # Drop, create, migrate, seed
docker-compose exec postgres psql -U zaprank -d zaprank_production  # Database console

# 🌐 CADDY (PRODUCTION)
# ---------------------
systemctl status caddy                      # Check Caddy status
systemctl restart caddy                     # Restart Caddy
journalctl -u caddy -f                     # View Caddy logs
caddy reload --config /etc/caddy/Caddyfile # Reload config

# 🔧 PRODUCTION DEPLOYMENT
# ------------------------
sudo ./deploy.sh                            # One-command deployment
docker-compose exec app bin/rails db:migrate  # Run migrations
docker-compose restart app                  # Restart after code changes

# 🔍 DEBUGGING
# ------------
docker-compose logs --tail=100 app          # Last 100 log lines
docker-compose exec app bin/rails runner 'puts Zap.count'  # Run code
docker-compose exec postgres pg_dump -U zaprank zaprank_production > backup.sql  # Backup

# 📈 USEFUL QUERIES
# -----------------
# In Rails console or database:
Zap.count                                   # Total zaps
Profile.count                               # Total profiles
Zap.leaderboard(limit: 10)                 # Top 10 zappers
Profile.needs_metadata_refresh.count       # Profiles needing metadata
