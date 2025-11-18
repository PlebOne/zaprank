# 🛠️ ZapRank Complete Setup Guide

This document contains the **exact commands and steps** to recreate ZapRank from scratch.

---

## 📋 Exact Rails New Command

```bash
rails new zaprank \
  --database=postgresql \
  --css=tailwind \
  --javascript=importmap \
  --skip-test \
  --skip-jbuilder
  
cd zaprank
```

---

## 📦 Gemfile (Exact Versions - November 2025)

```ruby
source "https://rubygems.org"

# Rails 8.0+
gem "rails", "~> 8.0"

# Core Rails components
gem "propshaft"
gem "pg", "~> 1.1"
gem "puma", ">= 5.0"

# Hotwire stack
gem "importmap-rails"
gem "turbo-rails"
gem "stimulus-rails"

# Styling
gem "tailwindcss-rails"

# Solid stack - PostgreSQL-backed everything (NO Redis)
gem "solid_cache"
gem "solid_queue"
gem "solid_cable"

# Charts and data visualization
gem "chartkick"
gem "groupdate"

# JSON handling and websockets
gem "faye-websocket"
gem "oj"

# Deployment
gem "kamal", require: false
gem "thruster", require: false

# Utilities
gem "tzinfo-data", platforms: %i[ windows jruby ]

group :development, :test do
  gem "debug", platforms: %i[ mri windows ], require: "debug/prelude"
  gem "brakeman", require: false
  gem "rubocop-rails-omakase", require: false
end

group :development do
  gem "web-console"
end
```

---

## 🗄️ Database Schema

### Migrations Created

1. **20251118000001_enable_timescaledb.rb** - Enables TimescaleDB extension
2. **20251118000002_create_profiles.rb** - Creates profiles table
3. **20251118000003_create_zaps.rb** - Creates zaps hypertable with continuous aggregates

### Tables

**profiles**
- `pubkey` (string, 64 chars, unique, indexed)
- `npub` (string, 64 chars, indexed)
- `name`, `display_name`, `picture`, `nip05`, `lud16`, `about`
- `metadata_fetched_at`, `metadata_fetch_attempts`
- `total_sats_sent` (bigint), `total_zaps_sent` (integer)
- `first_zap_at`, `last_zap_at`

**zaps** (TimescaleDB Hypertable)
- `event_id` (string, 64 chars, unique, indexed)
- `zapper_pubkey`, `recipient_pubkey` (string, 64 chars, indexed)
- `amount_msat` (bigint)
- `bolt11`, `description` (text)
- `paid_at` (datetime, partitioned), `paid_at_unix` (bigint)
- `raw_event` (jsonb)
- `profile_id` (foreign key, optional)

**Continuous Aggregate**: `zap_leaderboard_hourly`
- Hourly time buckets
- Aggregates: zap_count, total_msat per zapper
- Auto-refreshes every hour

---

## 🎨 Key Files Created

### Models
- `app/models/profile.rb` - Profile model with metadata management
- `app/models/zap.rb` - Zap model with leaderboard queries

### Controllers
- `app/controllers/leaderboards_controller.rb` - Leaderboard with time periods
- `app/controllers/profiles_controller.rb` - Profile pages with charts

### Views
- `app/views/layouts/application.html.erb` - Dark mode layout with Turbo Streams
- `app/views/leaderboards/show.html.erb` - Leaderboard page with period selector
- `app/views/leaderboards/_table.html.erb` - Leaderboard table partial
- `app/views/profiles/show.html.erb` - Profile page with stats and chart

### Background Jobs
- `app/jobs/zap_ingester_job.rb` - Connects to 30+ relays, ingests zaps 24/7
- `app/jobs/profile_resolver_job.rb` - Fetches kind 0 metadata

### Configuration
- `config/database.yml` - PostgreSQL + TimescaleDB config
- `config/routes.rb` - Routes for leaderboard and profiles

### Deployment
- `Dockerfile` - Multi-stage production Docker build
- `docker-compose.yml` - Full stack (app + postgres + worker)
- `Caddyfile` - Reverse proxy with automatic HTTPS
- `init-db.sh` - TimescaleDB initialization script
- `deploy.sh` - One-command production deployment

### Tasks
- `lib/tasks/zaprank.rake` - Rake tasks for ingester, stats, metadata

---

## 🚀 Deployment Steps

### Local Development

```bash
# 1. Install dependencies
bundle install

# 2. Start PostgreSQL with TimescaleDB
docker-compose up -d postgres

# 3. Setup database
bin/rails db:create db:migrate db:seed

# 4. Start Rails server
bin/dev

# 5. Start zap ingester (separate terminal)
bin/rails zaprank:start_ingester
```

### Production VPS (Ubuntu 24.04)

```bash
# 1. Clone and navigate
git clone https://github.com/yourusername/zaprank.git
cd zaprank

# 2. Run deploy script
sudo ./deploy.sh

# 3. Install Caddy
apt install -y debian-keyring debian-archive-keyring apt-transport-https curl
curl -1sLf 'https://dl.cloudsmith.io/public/caddy/stable/gpg.key' | \
  gpg --dearmor -o /usr/share/keyrings/caddy-stable-archive-keyring.gpg
curl -1sLf 'https://dl.cloudsmith.io/public/caddy/stable/debian.deb.txt' | \
  tee /etc/apt/sources.list.d/caddy-stable.list
apt update && apt install caddy

# 4. Configure Caddy
cp Caddyfile /etc/caddy/Caddyfile
nano /etc/caddy/Caddyfile  # Update domain
systemctl enable --now caddy

# Done! Site live at https://your-domain.com
```

---

## 🔧 Environment Variables

Required in `.env`:

```bash
DATABASE_PASSWORD=your_secure_password
SECRET_KEY_BASE=your_64_char_secret_key
RAILS_MASTER_KEY=your_master_key_from_config_master_key
```

Generate with:
```bash
rails secret  # For SECRET_KEY_BASE
cat config/master.key  # For RAILS_MASTER_KEY
```

---

## 📊 Key Features Implemented

✅ Real-time zap ingestion from 30+ relays  
✅ TimescaleDB hypertables for time-series optimization  
✅ Continuous aggregates for fast leaderboard queries  
✅ Hotwire Turbo Streams for live updates (15s refresh)  
✅ Profile metadata caching (24h TTL)  
✅ Beautiful dark-mode Tailwind UI  
✅ Mobile-responsive design  
✅ Docker + Caddy production deployment  
✅ Solid Queue for background jobs (no Redis)  
✅ Profile pages with charts and stats  
✅ Multiple time period leaderboards (all-time, 30d, 7d, 24h)  
✅ Automatic HTTPS with Caddy  
✅ Health checks and monitoring  

---

## 🐳 Docker Services

**postgres** (timescale/timescaledb:latest-pg16)
- TimescaleDB-enabled PostgreSQL 16
- Data persisted in volume
- Auto-initializes extensions

**app** (Rails application)
- Runs web server on port 3000 (via Thruster)
- Connects to postgres
- Serves HTTP requests

**worker** (Background job processor)
- Runs Solid Queue
- Processes ZapIngesterJob 24/7
- Handles ProfileResolverJob queue

---

## 🎯 Production Checklist

- [ ] Set strong `DATABASE_PASSWORD` in `.env`
- [ ] Set `SECRET_KEY_BASE` in `.env`
- [ ] Copy `config/master.key` to `.env` as `RAILS_MASTER_KEY`
- [ ] Update domain in `Caddyfile`
- [ ] Configure firewall (allow 80, 443, 22)
- [ ] Setup automated backups for PostgreSQL
- [ ] Monitor disk space (zaps table grows over time)
- [ ] Setup log rotation
- [ ] Configure alerts for worker failures
- [ ] Test disaster recovery

---

## 📈 Performance Targets

- **Leaderboard queries**: < 80ms (with 500M+ zaps)
- **Profile page load**: < 200ms
- **Turbo Stream updates**: 15s interval
- **Zap ingestion latency**: < 5s from relay to database
- **Database size**: ~100GB per 100M zaps

---

## 🔐 Security Considerations

✅ Environment variables for secrets  
✅ Database connections over localhost/internal network  
✅ HTTPS enforced via Caddy  
✅ Security headers configured  
✅ Non-root user in Docker  
✅ Prepared statements for SQL  
✅ Input validation on all models  
✅ CORS disabled  
✅ No exposed admin panels  

---

## 🧪 Testing Commands

```bash
# Database stats
bin/rails zaprank:stats

# Recalculate profile stats
bin/rails zaprank:recalculate_stats

# Fetch missing metadata
bin/rails zaprank:fetch_metadata

# Check logs
docker-compose logs -f app
docker-compose logs -f worker

# Database console
docker-compose exec postgres psql -U zaprank -d zaprank_production
```

---

## 📚 Stack Summary

| Layer | Technology |
|-------|------------|
| Language | Ruby 3.4.7 |
| Framework | Rails 8.1 |
| Database | PostgreSQL 16 + TimescaleDB |
| Jobs | Solid Queue |
| Cache | Solid Cache |
| WebSockets | Solid Cable |
| Frontend | Hotwire (Turbo + Stimulus) |
| CSS | Tailwind CSS 4 |
| Charts | Chartkick + Chart.js |
| Nostr | Faye::WebSocket + EventMachine |
| Reverse Proxy | Caddy 2 |
| Container | Docker + Docker Compose |

---

**Total Files Created**: 25+  
**Lines of Code**: ~2,500+  
**Setup Time**: < 10 minutes  
**Dependencies**: 115 gems (via bundle)

---

*This setup guide ensures ZapRank can be deployed anywhere, anytime, with zero ambiguity.*
