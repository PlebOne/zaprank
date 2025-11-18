# 🚀 ZapRank Production Deployment Checklist

## Pre-Deployment

- [ ] Server provisioned (Ubuntu 24.04 LTS, 4GB+ RAM, 50GB+ SSD)
- [ ] DNS A record pointing to server IP
- [ ] SSH access configured
- [ ] Docker installed on server
- [ ] Git repository accessible from server
- [ ] Domain name ready (e.g., zaprank.com)

## Security Setup

- [ ] Generate strong `DATABASE_PASSWORD`
- [ ] Generate `SECRET_KEY_BASE` with `rails secret`
- [ ] Copy `config/master.key` from dev environment
- [ ] Create `.env` file from `.env.example`
- [ ] Set all environment variables in `.env`
- [ ] Review and update security headers in Caddyfile
- [ ] Configure firewall (ufw):
  ```bash
  ufw allow 22/tcp   # SSH
  ufw allow 80/tcp   # HTTP
  ufw allow 443/tcp  # HTTPS
  ufw enable
  ```

## Database Setup

- [ ] Review `docker-compose.yml` postgres configuration
- [ ] Ensure `init-db.sh` is executable (`chmod +x`)
- [ ] Verify TimescaleDB will be enabled
- [ ] Plan backup strategy:
  ```bash
  # Example backup script
  docker-compose exec postgres pg_dump -U zaprank zaprank_production > backup.sql
  ```

## Application Deployment

- [ ] Clone repository to `/opt/zaprank` (or your preferred location)
- [ ] Run `./deploy.sh` script
- [ ] Verify all containers are running: `docker-compose ps`
- [ ] Check app logs: `docker-compose logs -f app`
- [ ] Check worker logs: `docker-compose logs -f worker`
- [ ] Verify database migrations ran successfully
- [ ] Optionally seed database: `docker-compose exec app bin/rails db:seed`

## Caddy/HTTPS Setup

- [ ] Install Caddy following README instructions
- [ ] Copy `Caddyfile` to `/etc/caddy/Caddyfile`
- [ ] Update domain name in Caddyfile
- [ ] Test Caddyfile: `caddy validate --config /etc/caddy/Caddyfile`
- [ ] Start Caddy: `systemctl enable --now caddy`
- [ ] Verify HTTPS certificate obtained: `journalctl -u caddy -f`
- [ ] Test site: `curl https://your-domain.com`

## Post-Deployment Verification

- [ ] Visit `https://your-domain.com` in browser
- [ ] Verify leaderboard loads (should show seeded data or empty state)
- [ ] Check all period tabs work (All Time, 30d, 7d, 24h)
- [ ] Verify worker is ingesting zaps: `docker-compose logs worker | grep "Zap ingested"`
- [ ] Check database stats: `docker-compose exec app bin/rails zaprank:stats`
- [ ] Test profile page (click on any zapper)
- [ ] Verify auto-refresh works (wait 15 seconds)
- [ ] Test on mobile device
- [ ] Check page load times (< 500ms)

## Monitoring Setup

- [ ] Setup log rotation:
  ```bash
  # Add to /etc/logrotate.d/zaprank
  /opt/zaprank/log/*.log {
    daily
    rotate 14
    compress
    delaycompress
    notifempty
    copytruncate
  }
  ```

- [ ] Setup automated database backups:
  ```bash
  # Add to crontab
  0 2 * * * docker-compose -f /opt/zaprank/docker-compose.yml exec -T postgres pg_dump -U zaprank zaprank_production | gzip > /backups/zaprank_$(date +\%Y\%m\%d).sql.gz
  ```

- [ ] Configure disk space alerts
- [ ] Setup uptime monitoring (e.g., UptimeRobot)
- [ ] Consider application monitoring (e.g., AppSignal, Sentry)

## Systemd Service (Optional)

- [ ] Copy `zaprank.service` to `/etc/systemd/system/`
- [ ] Enable service: `systemctl enable zaprank`
- [ ] Start service: `systemctl start zaprank`
- [ ] Verify status: `systemctl status zaprank`

## Performance Tuning

- [ ] Monitor database size: 
  ```sql
  SELECT pg_size_pretty(pg_database_size('zaprank_production'));
  ```
- [ ] Check TimescaleDB chunk statistics
- [ ] Review continuous aggregate refresh policy
- [ ] Monitor worker job queue backlog
- [ ] Consider scaling workers if needed:
  ```bash
  docker-compose up -d --scale worker=3
  ```

## Final Checks

- [ ] SSL certificate valid and trusted (check in browser)
- [ ] www redirect working (if configured)
- [ ] Gzip compression enabled (check headers)
- [ ] Security headers present (check with securityheaders.com)
- [ ] Robots.txt accessible
- [ ] Favicon loading
- [ ] No JavaScript errors in browser console
- [ ] No 404 errors in logs
- [ ] All environment variables set correctly
- [ ] Database connections stable

## Documentation

- [ ] Document server details (IP, credentials location)
- [ ] Document backup procedures
- [ ] Document rollback procedures
- [ ] Create runbook for common issues
- [ ] Share access with team (if applicable)

## Announce Launch! 🎉

- [ ] Post on Nostr
- [ ] Share on Twitter
- [ ] Update README with live URL
- [ ] Monitor for first zaps to appear
- [ ] Celebrate! 🍾

---

## Common Issues & Solutions

### Zaps not appearing
```bash
# Check worker logs
docker-compose logs -f worker

# Manually test ingester
docker-compose exec app bin/rails runner 'ZapIngesterJob.perform_now'

# Check relay connections
docker-compose logs worker | grep "Connected to"
```

### Database connection errors
```bash
# Check postgres health
docker-compose exec postgres pg_isready -U zaprank

# Restart postgres
docker-compose restart postgres

# Check connection from app
docker-compose exec app bin/rails runner 'puts ActiveRecord::Base.connection.execute("SELECT 1").first'
```

### Slow queries
```sql
-- Check continuous aggregate status
SELECT * FROM timescaledb_information.continuous_aggregates;

-- Manually refresh if needed
CALL refresh_continuous_aggregate('zap_leaderboard_hourly', NULL, NULL);
```

### Out of disk space
```bash
# Check disk usage
df -h

# Clean old Docker images
docker system prune -a

# Archive old logs
tar -czf logs_$(date +%Y%m%d).tar.gz log/*.log && rm log/*.log

# Consider TimescaleDB data retention policies
```

---

## Rollback Procedure

If something goes wrong:

```bash
# 1. Stop services
docker-compose down

# 2. Restore database backup
docker-compose up -d postgres
docker-compose exec -T postgres psql -U zaprank zaprank_production < backup.sql

# 3. Checkout previous version
git checkout <previous-commit>

# 4. Restart services
docker-compose up -d

# 5. Verify
docker-compose logs -f app
```

---

**Deployment Status**: ⬜ Not Started | 🟡 In Progress | ✅ Complete

**Last Updated**: November 18, 2025  
**Deployed By**: _____________  
**Deployment Date**: _____________  
**Live URL**: _____________
