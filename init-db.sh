#!/bin/bash
set -e

# Initialize TimescaleDB extension
psql -v ON_ERROR_STOP=1 --username "$POSTGRES_USER" --dbname "$POSTGRES_DB" <<-EOSQL
    CREATE EXTENSION IF NOT EXISTS timescaledb CASCADE;
    
    -- Create additional databases for Solid stack
    CREATE DATABASE ${POSTGRES_DB}_cache;
    CREATE DATABASE ${POSTGRES_DB}_queue;
    CREATE DATABASE ${POSTGRES_DB}_cable;
    
    -- Enable TimescaleDB on all databases
    \c ${POSTGRES_DB}_cache
    CREATE EXTENSION IF NOT EXISTS timescaledb CASCADE;
    
    \c ${POSTGRES_DB}_queue
    CREATE EXTENSION IF NOT EXISTS timescaledb CASCADE;
    
    \c ${POSTGRES_DB}_cable
    CREATE EXTENSION IF NOT EXISTS timescaledb CASCADE;
EOSQL

echo "TimescaleDB initialized successfully"
