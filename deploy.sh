#!/bin/bash
set -e

echo "🚀 ZapRank Production Deployment Script"
echo "========================================"
echo ""

# Check if running as root
if [ "$EUID" -ne 0 ]; then
  echo "❌ Please run as root (or with sudo)"
  exit 1
fi

# Check if Docker is installed
if ! command -v docker &> /dev/null; then
  echo "📦 Installing Docker..."
  curl -fsSL https://get.docker.com | sh
  systemctl enable --now docker
  echo "✅ Docker installed"
else
  echo "✅ Docker already installed"
fi

# Check if Docker Compose is available
if ! docker compose version &> /dev/null; then
  echo "❌ Docker Compose not available. Please install Docker Compose plugin."
  exit 1
else
  echo "✅ Docker Compose available"
fi

# Create .env if it doesn't exist
if [ ! -f .env ]; then
  echo "📝 Creating .env file..."
  cp .env.example .env
  
  # Generate random secrets
  SECRET_KEY=$(docker run --rm ruby:3.4-slim ruby -e "require 'securerandom'; puts SecureRandom.hex(64)")
  DB_PASSWORD=$(docker run --rm ruby:3.4-slim ruby -e "require 'securerandom'; puts SecureRandom.hex(32)")
  
  # Update .env
  sed -i "s/change_this_secure_password/$DB_PASSWORD/g" .env
  sed -i "s/change_this_to_a_random_secret_key_at_least_30_characters_long/$SECRET_KEY/g" .env
  
  echo "⚠️  IMPORTANT: Edit .env and set RAILS_MASTER_KEY"
  echo "   Get it from config/master.key in your dev environment"
  echo ""
  read -p "Press Enter after editing .env..."
fi

echo "🛠 Building Docker images..."
docker compose build --pull

echo "🐳 Starting Docker containers..."
docker compose up -d --remove-orphans

echo "⏳ Waiting for database to be ready..."
sleep 10

echo "📊 Setting up database..."
docker compose exec -T app bin/rails db:prepare
docker compose exec -T app bin/rails db:migrate

echo "🌱 Seeding database (optional)..."
read -p "Seed with sample data? (y/N) " -n 1 -r
echo
if [[ $REPLY =~ ^[Yy]$ ]]; then
  docker compose exec -T app bin/rails db:seed
fi

echo ""
echo "✅ ZapRank deployed successfully!"
echo ""
echo "📋 Next steps:"
echo "   1. Install Caddy for HTTPS (see README)"
echo "   2. Configure your domain in Caddyfile"
echo "   3. Start Caddy: systemctl enable --now caddy"
echo ""
echo "📊 Useful commands:"
echo "   docker compose logs -f app     # View app logs"
echo "   docker compose logs -f worker  # View worker logs"
echo "   docker compose ps              # Check status"
echo "   docker compose restart         # Restart all services"
echo ""
echo "🌐 App running at: http://localhost:3000"
