# This file is auto-generated from the current state of the database. Instead
# of editing this file, please use the migrations feature of Active Record to
# incrementally modify your database, and then regenerate this schema definition.
#
# This file is the source Rails uses to define your schema when running `bin/rails
# db:schema:load`. When creating a new database, `bin/rails db:schema:load` tends to
# be faster and is potentially less error prone than running all of your
# migrations from scratch. Old migrations may fail to apply correctly if those
# migrations use external dependencies or application code.
#
# It's strongly recommended that you check this file into your version control system.

ActiveRecord::Schema[8.1].define(version: 2025_11_18_000003) do
  # These are extensions that must be enabled in order to support this database
  enable_extension "pg_catalog.plpgsql"
  enable_extension "timescaledb"

  create_table "profiles", force: :cascade do |t|
    t.text "about"
    t.datetime "created_at", null: false
    t.string "display_name"
    t.datetime "first_zap_at"
    t.datetime "last_zap_at"
    t.string "lud16"
    t.integer "metadata_fetch_attempts", default: 0
    t.datetime "metadata_fetched_at"
    t.string "name"
    t.string "nip05"
    t.string "npub", limit: 64, null: false
    t.string "picture"
    t.string "pubkey", limit: 64, null: false
    t.bigint "total_sats_sent", default: 0, null: false
    t.integer "total_zaps_sent", default: 0, null: false
    t.datetime "updated_at", null: false
    t.index ["last_zap_at"], name: "index_profiles_on_last_zap_at"
    t.index ["metadata_fetched_at"], name: "index_profiles_on_metadata_fetched_at"
    t.index ["npub"], name: "index_profiles_on_npub"
    t.index ["pubkey"], name: "index_profiles_on_pubkey", unique: true
    t.index ["total_sats_sent"], name: "index_profiles_on_total_sats_sent"
  end

  create_table "zaps", primary_key: ["id", "paid_at"], force: :cascade do |t|
    t.bigint "amount_msat", null: false
    t.text "bolt11"
    t.datetime "created_at", null: false
    t.integer "created_at_unix"
    t.text "description"
    t.string "event_id", limit: 64, null: false
    t.bigserial "id", null: false
    t.datetime "paid_at", null: false
    t.bigint "paid_at_unix", null: false
    t.bigint "profile_id"
    t.jsonb "raw_event"
    t.string "recipient_pubkey", limit: 64, null: false
    t.datetime "updated_at", null: false
    t.string "zapper_pubkey", limit: 64, null: false
    t.index ["amount_msat"], name: "index_zaps_on_amount_msat"
    t.index ["event_id", "paid_at"], name: "index_zaps_on_event_id_and_paid_at", unique: true
    t.index ["paid_at"], name: "index_zaps_on_paid_at"
    t.index ["paid_at_unix"], name: "index_zaps_on_paid_at_unix"
    t.index ["profile_id"], name: "index_zaps_on_profile_id"
    t.index ["recipient_pubkey"], name: "index_zaps_on_recipient_pubkey"
    t.index ["zapper_pubkey", "paid_at"], name: "index_zaps_on_zapper_pubkey_and_paid_at"
    t.index ["zapper_pubkey"], name: "index_zaps_on_zapper_pubkey"
  end
end
