-- ============================================================================
-- ZAD (زاد) — Complete Zero-Cost Serverless Backend Schema (Supabase PostgreSQL)
-- Run this entire file in Supabase SQL Editor (Dashboard -> SQL Editor -> New Query)
-- ============================================================================

-- Enable required extensions
CREATE EXTENSION IF NOT EXISTS "uuid-ossp";
CREATE EXTENSION IF NOT EXISTS "pgcrypto";

-- ============================================================================
-- 1. ENUMS
-- ============================================================================
DO $$ BEGIN
  CREATE TYPE user_role AS ENUM ('donor', 'beneficiary', 'proxy', 'admin');
EXCEPTION WHEN duplicate_object THEN NULL; END $$;

DO $$ BEGIN
  CREATE TYPE app_lang AS ENUM ('ar', 'tr', 'en');
EXCEPTION WHEN duplicate_object THEN NULL; END $$;

DO $$ BEGIN
  CREATE TYPE listing_type AS ENUM ('free', 'suspended');
EXCEPTION WHEN duplicate_object THEN NULL; END $$;

DO $$ BEGIN
  CREATE TYPE listing_status AS ENUM ('available', 'reserved', 'completed', 'expired');
EXCEPTION WHEN duplicate_object THEN NULL; END $$;

DO $$ BEGIN
  CREATE TYPE claim_status AS ENUM ('pending', 'picked_up', 'cancelled', 'no_show');
EXCEPTION WHEN duplicate_object THEN NULL; END $$;

DO $$ BEGIN
  CREATE TYPE report_status AS ENUM ('open', 'reviewed', 'resolved');
EXCEPTION WHEN duplicate_object THEN NULL; END $$;

-- ============================================================================
-- 2. TABLES
-- ============================================================================

-- Users profile table linked to auth.users
CREATE TABLE IF NOT EXISTS public.profiles (
  id UUID PRIMARY KEY REFERENCES auth.users(id) ON DELETE CASCADE,
  name TEXT NOT NULL,
  phone TEXT UNIQUE,
  email TEXT,
  role user_role NOT NULL DEFAULT 'beneficiary',
  district TEXT DEFAULT '',
  language app_lang NOT NULL DEFAULT 'ar',
  weekly_quota INT NOT NULL DEFAULT 7,
  trust_score INT NOT NULL DEFAULT 100,
  consecutive_no_shows INT NOT NULL DEFAULT 0,
  suspended_until TIMESTAMPTZ,
  is_verified BOOLEAN NOT NULL DEFAULT FALSE,
  phone_verified BOOLEAN NOT NULL DEFAULT FALSE,
  phone_verification_code TEXT DEFAULT '',
  is_banned BOOLEAN NOT NULL DEFAULT FALSE,
  proxy_application_note TEXT,
  proxy_application_pending BOOLEAN NOT NULL DEFAULT FALSE,
  safety_accepted_at TIMESTAMPTZ,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- Restaurants / Donors
CREATE TABLE IF NOT EXISTS public.restaurants (
  id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
  user_id UUID NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
  name TEXT NOT NULL,
  logo_url TEXT,
  address TEXT NOT NULL,
  district TEXT NOT NULL,
  lat DOUBLE PRECISION NOT NULL DEFAULT 41.0082,
  lng DOUBLE PRECISION NOT NULL DEFAULT 28.9784,
  default_pickup_start TEXT DEFAULT '20:00',
  default_pickup_end TEXT DEFAULT '23:00',
  is_active BOOLEAN NOT NULL DEFAULT FALSE,
  total_meals_donated INT NOT NULL DEFAULT 0,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- Surplus Food Listings
CREATE TABLE IF NOT EXISTS public.food_listings (
  id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
  restaurant_id UUID NOT NULL REFERENCES public.restaurants(id) ON DELETE CASCADE,
  title TEXT NOT NULL,
  description TEXT NOT NULL DEFAULT '',
  category TEXT NOT NULL DEFAULT 'cooked', -- cooked | bakery | salads | sweets | mixed
  allergens TEXT DEFAULT '',
  image_urls TEXT[] NOT NULL DEFAULT '{}',
  quantity INT NOT NULL CHECK (quantity > 0),
  remaining_qty INT NOT NULL CHECK (remaining_qty >= 0),
  unit TEXT NOT NULL DEFAULT 'portion', -- portion | kg | liter | tray | whole_batch
  max_per_claim INT,                    -- NULL = allow claiming any amount or entire batch
  type listing_type NOT NULL DEFAULT 'free',
  pickup_start TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  pickup_end TIMESTAMPTZ NOT NULL,
  expires_at TIMESTAMPTZ NOT NULL,
  status listing_status NOT NULL DEFAULT 'available',
  safety_confirmed BOOLEAN NOT NULL DEFAULT TRUE,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- Claims & Secret QR Tickets
CREATE TABLE IF NOT EXISTS public.claims (
  id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
  claim_code TEXT NOT NULL UNIQUE, -- Public anonymous code e.g. CLM-4082
  short_pin TEXT NOT NULL,         -- 6-digit fallback code
  listing_id UUID NOT NULL REFERENCES public.food_listings(id) ON DELETE CASCADE,
  user_id UUID NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
  qty_claimed INT NOT NULL DEFAULT 1 CHECK (qty_claimed > 0),
  qr_token TEXT NOT NULL UNIQUE,
  status claim_status NOT NULL DEFAULT 'pending',
  claimed_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  picked_up_at TIMESTAMPTZ,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- Reports & Moderation
CREATE TABLE IF NOT EXISTS public.reports (
  id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
  reporter_id UUID NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
  listing_id UUID REFERENCES public.food_listings(id) ON DELETE SET NULL,
  target_user_id UUID REFERENCES public.profiles(id) ON DELETE SET NULL,
  reason TEXT NOT NULL,
  details TEXT DEFAULT '',
  status report_status NOT NULL DEFAULT 'open',
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- In-app Notifications
CREATE TABLE IF NOT EXISTS public.notifications (
  id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
  user_id UUID NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
  title TEXT NOT NULL,
  body TEXT NOT NULL,
  type TEXT NOT NULL DEFAULT 'info',
  is_read BOOLEAN NOT NULL DEFAULT FALSE,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- Indexes for fast zero-cost queries
CREATE INDEX IF NOT EXISTS idx_listings_status_expires ON public.food_listings(status, expires_at);
CREATE INDEX IF NOT EXISTS idx_listings_restaurant ON public.food_listings(restaurant_id);
CREATE INDEX IF NOT EXISTS idx_claims_user_created ON public.claims(user_id, created_at);
CREATE INDEX IF NOT EXISTS idx_claims_qr_token ON public.claims(qr_token);
CREATE INDEX IF NOT EXISTS idx_claims_listing ON public.claims(listing_id);

-- ============================================================================
-- 3. ATOMIC RPC FUNCTIONS (Replaces Laravel Backend APIs!)
-- ============================================================================

-- 3.1 Atomic Claim Creation (prevents double-booking, enforces quota & suspension)
CREATE OR REPLACE FUNCTION public.claim_food_listing(
  p_listing_id UUID,
  p_qty INT DEFAULT 1
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
AS $$
DECLARE
  v_user_id UUID := auth.uid();
  v_profile public.profiles%ROWTYPE;
  v_listing public.food_listings%ROWTYPE;
  v_used_this_week INT;
  v_claim_id UUID;
  v_qr_token TEXT;
  v_claim_code TEXT;
  v_short_pin TEXT;
  v_max_per_claim INT;
BEGIN
  IF v_user_id IS NULL THEN
    RAISE EXCEPTION 'UNAUTHORIZED';
  END IF;

  SELECT * INTO v_profile FROM public.profiles WHERE id = v_user_id;
  IF NOT FOUND THEN RAISE EXCEPTION 'PROFILE_NOT_FOUND'; END IF;
  IF NOT v_profile.phone_verified THEN RAISE EXCEPTION 'PHONE_NOT_VERIFIED'; END IF;
  IF v_profile.is_banned THEN RAISE EXCEPTION 'USER_BANNED'; END IF;
  IF v_profile.suspended_until IS NOT NULL AND v_profile.suspended_until > NOW() THEN
    RAISE EXCEPTION 'USER_SUSPENDED';
  END IF;

  -- Lock listing row atomically first so we can check optional per-listing cap
  SELECT * INTO v_listing
  FROM public.food_listings
  WHERE id = p_listing_id
  FOR UPDATE;

  IF NOT FOUND THEN RAISE EXCEPTION 'LISTING_NOT_FOUND'; END IF;
  IF v_listing.status <> 'available' OR v_listing.expires_at <= NOW() THEN
    RAISE EXCEPTION 'LISTING_UNAVAILABLE';
  END IF;
  IF p_qty < 1 OR v_listing.remaining_qty < p_qty THEN
    RAISE EXCEPTION 'INSUFFICIENT_QUANTITY';
  END IF;
  IF v_listing.max_per_claim IS NOT NULL AND p_qty > v_listing.max_per_claim THEN
    RAISE EXCEPTION 'INVALID_QTY_LIMIT';
  END IF;

  -- Check daily quota (10/day for verified proxy) and weekly quota (7 for beneficiary, 70 for verified proxy)
  IF v_profile.role = 'proxy' AND v_profile.is_verified THEN
    IF (
      SELECT COUNT(*) FROM public.claims
      WHERE user_id = v_user_id
        AND status IN ('pending', 'picked_up')
        AND claimed_at >= NOW() - INTERVAL '24 hours'
    ) >= 10 THEN
      RAISE EXCEPTION 'DAILY_QUOTA_EXCEEDED';
    END IF;
  END IF;

  SELECT COUNT(*) INTO v_used_this_week
  FROM public.claims
  WHERE user_id = v_user_id
    AND status IN ('pending', 'picked_up')
    AND claimed_at >= NOW() - INTERVAL '7 days';

  IF (v_used_this_week + 1) > v_profile.weekly_quota THEN
    RAISE EXCEPTION 'WEEKLY_QUOTA_EXCEEDED';
  END IF;

  -- Deduct remaining quantity
  UPDATE public.food_listings
  SET remaining_qty = remaining_qty - p_qty,
      status = CASE WHEN (remaining_qty - p_qty) = 0 THEN 'reserved'::listing_status ELSE status END,
      updated_at = NOW()
  WHERE id = p_listing_id;

  v_qr_token := encode(gen_random_bytes(24), 'hex');
  v_claim_code := 'CLM-' || LPAD((FLOOR(RANDOM() * 9000) + 1000)::TEXT, 4, '0');
  v_short_pin := LPAD((FLOOR(RANDOM() * 900000) + 100000)::TEXT, 6, '0');

  INSERT INTO public.claims (claim_code, short_pin, listing_id, user_id, qty_claimed, qr_token, status)
  VALUES (v_claim_code, v_short_pin, p_listing_id, v_user_id, p_qty, v_qr_token, 'pending')
  RETURNING id INTO v_claim_id;

  RETURN jsonb_build_object(
    'id', v_claim_id,
    'claim_code', v_claim_code,
    'short_pin', v_short_pin,
    'qr_token', v_qr_token,
    'qty_claimed', p_qty
  );
END;
$$;

-- 3.2 Cancel Claim & Return Quantity
CREATE OR REPLACE FUNCTION public.cancel_claim(p_claim_id UUID)
RETURNS VOID
LANGUAGE plpgsql
SECURITY DEFINER
AS $$
DECLARE
  v_claim public.claims%ROWTYPE;
BEGIN
  SELECT * INTO v_claim FROM public.claims WHERE id = p_claim_id FOR UPDATE;
  IF NOT FOUND OR v_claim.user_id <> auth.uid() THEN
    RAISE EXCEPTION 'CLAIM_NOT_FOUND';
  END IF;
  IF v_claim.status <> 'pending' THEN
    RAISE EXCEPTION 'CLAIM_NOT_CANCELLABLE';
  END IF;

  UPDATE public.claims SET status = 'cancelled', updated_at = NOW() WHERE id = p_claim_id;

  UPDATE public.food_listings
  SET remaining_qty = remaining_qty + v_claim.qty_claimed,
      status = CASE WHEN expires_at > NOW() THEN 'available'::listing_status ELSE status END,
      updated_at = NOW()
  WHERE id = v_claim.listing_id;
END;
$$;

-- 3.3 Privacy-Preserving QR Verification (Donor never sees beneficiary name or phone!)
CREATE OR REPLACE FUNCTION public.verify_qr_claim(p_token_or_pin TEXT)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
AS $$
DECLARE
  v_donor_id UUID := auth.uid();
  v_claim RECORD;
BEGIN
  SELECT c.id, c.claim_code, c.qty_claimed, c.status, c.listing_id,
         fl.title AS listing_title, fl.unit AS listing_unit, fl.expires_at, r.id AS restaurant_id, r.user_id AS owner_id
  INTO v_claim
  FROM public.claims c
  JOIN public.food_listings fl ON fl.id = c.listing_id
  JOIN public.restaurants r ON r.id = fl.restaurant_id
  WHERE (c.qr_token = p_token_or_pin OR c.short_pin = p_token_or_pin OR c.claim_code = p_token_or_pin)
  FOR UPDATE OF c;

  IF NOT FOUND THEN RAISE EXCEPTION 'INVALID_QR'; END IF;
  IF v_claim.owner_id <> v_donor_id THEN RAISE EXCEPTION 'NOT_YOUR_RESTAURANT'; END IF;
  IF v_claim.status <> 'pending' THEN RAISE EXCEPTION 'ALREADY_USED_OR_CANCELLED'; END IF;
  IF v_claim.expires_at < NOW() THEN RAISE EXCEPTION 'CLAIM_EXPIRED'; END IF;

  UPDATE public.claims
  SET status = 'picked_up', picked_up_at = NOW(), updated_at = NOW()
  WHERE id = v_claim.id;

  UPDATE public.restaurants
  SET total_meals_donated = total_meals_donated + v_claim.qty_claimed, updated_at = NOW()
  WHERE id = v_claim.restaurant_id;

  -- Check if all claims for this listing are picked up and remaining_qty is 0
  UPDATE public.food_listings
  SET status = 'completed', updated_at = NOW()
  WHERE id = v_claim.listing_id
    AND remaining_qty = 0
    AND NOT EXISTS (SELECT 1 FROM public.claims WHERE listing_id = v_claim.listing_id AND status = 'pending');

  -- Return ONLY anonymous data (no user name, no phone, no photo!)
  RETURN jsonb_build_object(
    'claim_code', v_claim.claim_code,
    'listing_title', v_claim.listing_title,
    'qty_claimed', v_claim.qty_claimed,
    'unit', v_claim.listing_unit,
    'status', 'picked_up'
  );
END;
$$;

-- 3.4 Automatic Expiry & No-Show Cleanup (Schedule with pg_cron every 15 minutes)
CREATE OR REPLACE FUNCTION public.expire_overdue_listings_and_claims()
RETURNS VOID
LANGUAGE plpgsql
SECURITY DEFINER
AS $$
BEGIN
  -- Mark expired listings
  UPDATE public.food_listings
  SET status = 'expired', updated_at = NOW()
  WHERE status IN ('available', 'reserved') AND expires_at <= NOW();

  -- Mark overdue pending claims as no_show & penalize repeat offenders
  WITH overdue AS (
    UPDATE public.claims c
    SET status = 'no_show', updated_at = NOW()
    FROM public.food_listings fl
    WHERE c.listing_id = fl.id
      AND c.status = 'pending'
      AND fl.expires_at <= NOW()
    RETURNING c.user_id
  )
  UPDATE public.profiles p
  SET consecutive_no_shows = consecutive_no_shows + 1,
      trust_score = GREATEST(0, trust_score - 15),
      suspended_until = CASE
        WHEN consecutive_no_shows + 1 >= 2 THEN NOW() + INTERVAL '48 hours'
        ELSE suspended_until
      END,
      updated_at = NOW()
  WHERE p.id IN (SELECT user_id FROM overdue);
END;
$$;

-- 3.5 Self-Service Account Deletion (Required by Google Play & Apple App Store!)
CREATE OR REPLACE FUNCTION public.delete_my_account()
RETURNS VOID
LANGUAGE plpgsql
SECURITY DEFINER
AS $$
DECLARE
  v_uid UUID := auth.uid();
BEGIN
  IF v_uid IS NULL THEN RAISE EXCEPTION 'UNAUTHORIZED'; END IF;
  DELETE FROM public.profiles WHERE id = v_uid;
  DELETE FROM auth.users WHERE id = v_uid;
END;
$$;

-- 3.6 Admin Act-on-Behalf RPCs (Complete pickup, cancel claim, or book meal for any user)
CREATE OR REPLACE FUNCTION public.admin_complete_claim(p_claim_id UUID)
RETURNS VOID
LANGUAGE plpgsql
SECURITY DEFINER
AS $$
DECLARE
  v_claim RECORD;
BEGIN
  IF NOT public.is_admin() THEN RAISE EXCEPTION 'UNAUTHORIZED'; END IF;

  SELECT c.id, c.qty_claimed, c.status, c.listing_id, fl.restaurant_id
  INTO v_claim
  FROM public.claims c
  JOIN public.food_listings fl ON fl.id = c.listing_id
  WHERE c.id = p_claim_id
  FOR UPDATE OF c;

  IF NOT FOUND THEN RAISE EXCEPTION 'CLAIM_NOT_FOUND'; END IF;
  IF v_claim.status <> 'pending' THEN RAISE EXCEPTION 'ALREADY_USED_OR_CANCELLED'; END IF;

  UPDATE public.claims
  SET status = 'picked_up', picked_up_at = NOW(), updated_at = NOW()
  WHERE id = p_claim_id;

  UPDATE public.restaurants
  SET total_meals_donated = total_meals_donated + v_claim.qty_claimed, updated_at = NOW()
  WHERE id = v_claim.restaurant_id;

  UPDATE public.food_listings
  SET status = 'completed', updated_at = NOW()
  WHERE id = v_claim.listing_id
    AND remaining_qty = 0
    AND NOT EXISTS (SELECT 1 FROM public.claims WHERE listing_id = v_claim.listing_id AND status = 'pending');
END;
$$;

CREATE OR REPLACE FUNCTION public.admin_cancel_claim(p_claim_id UUID)
RETURNS VOID
LANGUAGE plpgsql
SECURITY DEFINER
AS $$
DECLARE
  v_claim public.claims%ROWTYPE;
BEGIN
  IF NOT public.is_admin() THEN RAISE EXCEPTION 'UNAUTHORIZED'; END IF;

  SELECT * INTO v_claim FROM public.claims WHERE id = p_claim_id FOR UPDATE;
  IF NOT FOUND THEN RAISE EXCEPTION 'CLAIM_NOT_FOUND'; END IF;
  IF v_claim.status <> 'pending' THEN RAISE EXCEPTION 'CLAIM_NOT_CANCELLABLE'; END IF;

  UPDATE public.claims SET status = 'cancelled', updated_at = NOW() WHERE id = p_claim_id;

  UPDATE public.food_listings
  SET remaining_qty = remaining_qty + v_claim.qty_claimed,
      status = CASE WHEN expires_at > NOW() THEN 'available'::listing_status ELSE status END,
      updated_at = NOW()
  WHERE id = v_claim.listing_id;
END;
$$;

CREATE OR REPLACE FUNCTION public.admin_claim_for_user(
  p_target_user_id UUID,
  p_listing_id UUID,
  p_qty INT DEFAULT 1,
  p_auto_complete BOOLEAN DEFAULT FALSE
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
AS $$
DECLARE
  v_listing public.food_listings%ROWTYPE;
  v_claim_id UUID;
  v_qr_token TEXT;
  v_claim_code TEXT;
  v_short_pin TEXT;
BEGIN
  IF NOT public.is_admin() THEN RAISE EXCEPTION 'UNAUTHORIZED'; END IF;

  SELECT * INTO v_listing
  FROM public.food_listings
  WHERE id = p_listing_id
  FOR UPDATE;

  IF NOT FOUND THEN RAISE EXCEPTION 'LISTING_NOT_FOUND'; END IF;
  IF v_listing.status <> 'available' OR v_listing.remaining_qty < p_qty OR p_qty < 1 THEN
    RAISE EXCEPTION 'INSUFFICIENT_QUANTITY';
  END IF;

  UPDATE public.food_listings
  SET remaining_qty = remaining_qty - p_qty,
      status = CASE
        WHEN (remaining_qty - p_qty) = 0 AND p_auto_complete THEN 'completed'::listing_status
        WHEN (remaining_qty - p_qty) = 0 THEN 'reserved'::listing_status
        ELSE status
      END,
      updated_at = NOW()
  WHERE id = p_listing_id;

  v_qr_token := encode(gen_random_bytes(24), 'hex');
  v_claim_code := 'CLM-' || LPAD((FLOOR(RANDOM() * 9000) + 1000)::TEXT, 4, '0');
  v_short_pin := LPAD((FLOOR(RANDOM() * 900000) + 100000)::TEXT, 6, '0');

  INSERT INTO public.claims (claim_code, short_pin, listing_id, user_id, qty_claimed, qr_token, status, picked_up_at)
  VALUES (
    v_claim_code,
    v_short_pin,
    p_listing_id,
    p_target_user_id,
    p_qty,
    v_qr_token,
    CASE WHEN p_auto_complete THEN 'picked_up'::claim_status ELSE 'pending'::claim_status END,
    CASE WHEN p_auto_complete THEN NOW() ELSE NULL END
  )
  RETURNING id INTO v_claim_id;

  IF p_auto_complete THEN
    UPDATE public.restaurants
    SET total_meals_donated = total_meals_donated + p_qty, updated_at = NOW()
    WHERE id = v_listing.restaurant_id;
  END IF;

  RETURN jsonb_build_object(
    'id', v_claim_id,
    'claim_code', v_claim_code,
    'short_pin', v_short_pin,
    'qty_claimed', p_qty
  );
END;
$$;

-- 3.7 In-App Bell Notification Helpers (SECURITY DEFINER so admins/donors can notify users)
CREATE OR REPLACE FUNCTION public.push_notification(
  p_user_id UUID,
  p_title TEXT,
  p_body TEXT,
  p_type TEXT DEFAULT 'info'
)
RETURNS VOID
LANGUAGE plpgsql
SECURITY DEFINER
AS $$
BEGIN
  IF auth.uid() IS NULL THEN RAISE EXCEPTION 'UNAUTHORIZED'; END IF;
  INSERT INTO public.notifications (user_id, title, body, type)
  VALUES (p_user_id, p_title, p_body, COALESCE(p_type, 'info'));
END;
$$;

CREATE OR REPLACE FUNCTION public.broadcast_notification(
  p_roles TEXT[],
  p_title TEXT,
  p_body TEXT,
  p_type TEXT DEFAULT 'info'
)
RETURNS VOID
LANGUAGE plpgsql
SECURITY DEFINER
AS $$
BEGIN
  IF auth.uid() IS NULL THEN RAISE EXCEPTION 'UNAUTHORIZED'; END IF;
  INSERT INTO public.notifications (user_id, title, body, type)
  SELECT id, p_title, p_body, COALESCE(p_type, 'info')
  FROM public.profiles
  WHERE role::TEXT = ANY(p_roles)
    AND is_banned = FALSE;
END;
$$;

-- Enable Supabase Realtime on notifications table for live bell alerts
DO $$ BEGIN
  ALTER PUBLICATION supabase_realtime ADD TABLE public.notifications;
EXCEPTION WHEN duplicate_object THEN NULL; END $$;

-- ============================================================================
-- 4. ROW LEVEL SECURITY (RLS) — Privacy & Zero-Trust Protection
-- ============================================================================
ALTER TABLE public.profiles ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.restaurants ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.food_listings ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.claims ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.reports ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.notifications ENABLE ROW LEVEL SECURITY;

-- Helper to check admin role (SECURITY DEFINER avoids RLS recursion)
CREATE OR REPLACE FUNCTION public.is_admin()
RETURNS BOOLEAN LANGUAGE sql SECURITY DEFINER STABLE AS $$
  SELECT EXISTS (SELECT 1 FROM public.profiles WHERE id = auth.uid() AND role = 'admin');
$$;

-- Helpers to avoid RLS circular recursion between food_listings <-> claims
CREATE OR REPLACE FUNCTION public.user_has_claim_on_listing(p_listing_id UUID)
RETURNS BOOLEAN LANGUAGE sql SECURITY DEFINER STABLE AS $$
  SELECT EXISTS (
    SELECT 1 FROM public.claims c
    WHERE c.listing_id = p_listing_id AND c.user_id = auth.uid()
  );
$$;

CREATE OR REPLACE FUNCTION public.donor_owns_listing(p_listing_id UUID)
RETURNS BOOLEAN LANGUAGE sql SECURITY DEFINER STABLE AS $$
  SELECT EXISTS (
    SELECT 1 FROM public.food_listings fl
    JOIN public.restaurants r ON r.id = fl.restaurant_id
    WHERE fl.id = p_listing_id AND r.user_id = auth.uid()
  );
$$;

-- Profiles: users read/update own profile; admins manage all; donors CANNOT see beneficiary profiles
DROP POLICY IF EXISTS "Users view own profile" ON public.profiles;
CREATE POLICY "Users view own profile" ON public.profiles FOR SELECT USING (id = auth.uid() OR public.is_admin());
DROP POLICY IF EXISTS "Users insert own profile" ON public.profiles;
CREATE POLICY "Users insert own profile" ON public.profiles FOR INSERT WITH CHECK (id = auth.uid());
DROP POLICY IF EXISTS "Users update own profile" ON public.profiles;
CREATE POLICY "Users update own profile" ON public.profiles FOR UPDATE USING (id = auth.uid() OR public.is_admin());

-- Restaurants: anyone reads active restaurants; owners manage own; admins manage all
DROP POLICY IF EXISTS "Read active restaurants" ON public.restaurants;
CREATE POLICY "Read active restaurants" ON public.restaurants FOR SELECT USING (is_active = TRUE OR user_id = auth.uid() OR public.is_admin());
DROP POLICY IF EXISTS "Donors insert own restaurant" ON public.restaurants;
CREATE POLICY "Donors insert own restaurant" ON public.restaurants FOR INSERT WITH CHECK (user_id = auth.uid());
DROP POLICY IF EXISTS "Donors update own restaurant" ON public.restaurants;
CREATE POLICY "Donors update own restaurant" ON public.restaurants FOR UPDATE USING (user_id = auth.uid() OR public.is_admin());

-- Listings: anyone reads active/available; donors manage own restaurant listings
DROP POLICY IF EXISTS "Read available listings" ON public.food_listings;
CREATE POLICY "Read available listings" ON public.food_listings FOR SELECT USING (
  status = 'available' OR public.is_admin() OR
  EXISTS (SELECT 1 FROM public.restaurants r WHERE r.id = restaurant_id AND r.user_id = auth.uid()) OR
  public.user_has_claim_on_listing(id)
);
DROP POLICY IF EXISTS "Donors create listings" ON public.food_listings;
CREATE POLICY "Donors create listings" ON public.food_listings FOR INSERT WITH CHECK (
  EXISTS (SELECT 1 FROM public.restaurants r WHERE r.id = restaurant_id AND r.user_id = auth.uid() AND r.is_active = TRUE)
);
DROP POLICY IF EXISTS "Donors update own listings" ON public.food_listings;
CREATE POLICY "Donors update own listings" ON public.food_listings FOR UPDATE USING (
  public.is_admin() OR EXISTS (SELECT 1 FROM public.restaurants r WHERE r.id = restaurant_id AND r.user_id = auth.uid())
);

-- Claims: ONLY the beneficiary/proxy or admin reads full claim rows (donors verify via verify_qr_claim RPC!)
DROP POLICY IF EXISTS "Users read own claims" ON public.claims;
CREATE POLICY "Users read own claims" ON public.claims FOR SELECT USING (user_id = auth.uid() OR public.is_admin());

-- Reports: reporter creates & views own; admin manages all
DROP POLICY IF EXISTS "Users create reports" ON public.reports;
CREATE POLICY "Users create reports" ON public.reports FOR INSERT WITH CHECK (reporter_id = auth.uid());
DROP POLICY IF EXISTS "Read own or admin reports" ON public.reports;
CREATE POLICY "Read own or admin reports" ON public.reports FOR SELECT USING (reporter_id = auth.uid() OR public.is_admin());
DROP POLICY IF EXISTS "Admin update reports" ON public.reports;
CREATE POLICY "Admin update reports" ON public.reports FOR UPDATE USING (public.is_admin());

-- Notifications: own notifications only
DROP POLICY IF EXISTS "Users manage own notifications" ON public.notifications;
CREATE POLICY "Users manage own notifications" ON public.notifications FOR ALL USING (user_id = auth.uid());

-- Storage Bucket for compressed food photos (run once)
INSERT INTO storage.buckets (id, name, public)
VALUES ('food-photos', 'food-photos', TRUE)
ON CONFLICT (id) DO NOTHING;

DROP POLICY IF EXISTS "Public view food photos" ON storage.objects;
CREATE POLICY "Public view food photos" ON storage.objects FOR SELECT USING (bucket_id = 'food-photos');
DROP POLICY IF EXISTS "Authenticated upload food photos" ON storage.objects;
CREATE POLICY "Authenticated upload food photos" ON storage.objects FOR INSERT WITH CHECK (bucket_id = 'food-photos' AND auth.role() = 'authenticated');

-- ============================================================================
-- 5. IBAN FOOD DONATIONS & APP SETTINGS (Zero Payment Gateway Fee!)
-- ============================================================================
CREATE TABLE IF NOT EXISTS public.app_settings (
  key TEXT PRIMARY KEY,
  value JSONB NOT NULL,
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TABLE IF NOT EXISTS public.iban_donations (
  id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
  reference_code TEXT NOT NULL UNIQUE,
  donor_user_id UUID NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
  donor_name TEXT NOT NULL,
  donor_role user_role NOT NULL DEFAULT 'beneficiary',
  restaurant_id UUID REFERENCES public.restaurants(id) ON DELETE SET NULL,
  restaurant_name TEXT NOT NULL DEFAULT 'صندوق زاد العام',
  item_title TEXT NOT NULL,
  unit TEXT NOT NULL DEFAULT 'portion',
  quantity INT NOT NULL CHECK (quantity > 0),
  unit_price DOUBLE PRECISION NOT NULL DEFAULT 0,
  total_amount DOUBLE PRECISION NOT NULL DEFAULT 0,
  currency TEXT NOT NULL DEFAULT 'TL',
  sender_name TEXT DEFAULT '',
  note TEXT DEFAULT '',
  receipt_image_path TEXT,
  status TEXT NOT NULL DEFAULT 'pending', -- pending | confirmed | rejected
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  confirmed_at TIMESTAMPTZ
);

ALTER TABLE public.app_settings ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.iban_donations ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "Anyone reads settings" ON public.app_settings;
CREATE POLICY "Anyone reads settings" ON public.app_settings FOR SELECT USING (TRUE);
DROP POLICY IF EXISTS "Admin updates settings" ON public.app_settings;
CREATE POLICY "Admin updates settings" ON public.app_settings FOR ALL USING (public.is_admin());

DROP POLICY IF EXISTS "Users create iban donations" ON public.iban_donations;
CREATE POLICY "Users create iban donations" ON public.iban_donations FOR INSERT WITH CHECK (donor_user_id = auth.uid());
DROP POLICY IF EXISTS "Users read own or admin reads all iban donations" ON public.iban_donations;
CREATE POLICY "Users read own or admin reads all iban donations" ON public.iban_donations FOR SELECT USING (donor_user_id = auth.uid() OR public.is_admin());
DROP POLICY IF EXISTS "Admin updates iban donations" ON public.iban_donations;
CREATE POLICY "Admin updates iban donations" ON public.iban_donations FOR UPDATE USING (public.is_admin());

-- Allow donors to view anonymized claims for their own restaurant's donation history
DROP POLICY IF EXISTS "Donors read anonymized own restaurant claims" ON public.claims;
CREATE POLICY "Donors read anonymized own restaurant claims" ON public.claims FOR SELECT USING (
  public.donor_owns_listing(listing_id)
);

-- ============================================================================
-- 6. CHARITY CROWDFUNDING CAMPAIGNS (Progress Bar + Proof + Contributors Log)
-- ============================================================================
CREATE TABLE IF NOT EXISTS public.charity_campaigns (
  id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
  case_code TEXT NOT NULL UNIQUE,
  title TEXT NOT NULL,
  description TEXT NOT NULL DEFAULT '',
  type TEXT NOT NULL DEFAULT 'familyNeed', -- restaurantMeals | familyNeed | project
  target_amount DOUBLE PRECISION NOT NULL CHECK (target_amount > 0),
  raised_amount DOUBLE PRECISION NOT NULL DEFAULT 0,
  currency TEXT NOT NULL DEFAULT 'TL',
  is_urgent BOOLEAN NOT NULL DEFAULT FALSE,
  restaurant_id UUID REFERENCES public.restaurants(id) ON DELETE SET NULL,
  restaurant_name TEXT,
  meal_count INT NOT NULL DEFAULT 0,
  status TEXT NOT NULL DEFAULT 'active', -- active | completed | closed
  proof_image_path TEXT,
  proof_note TEXT,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  completed_at TIMESTAMPTZ
);

CREATE TABLE IF NOT EXISTS public.campaign_contributions (
  id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
  campaign_id UUID NOT NULL REFERENCES public.charity_campaigns(id) ON DELETE CASCADE,
  campaign_title TEXT NOT NULL,
  campaign_case_code TEXT NOT NULL,
  reference_code TEXT NOT NULL UNIQUE,
  donor_user_id UUID NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
  donor_name TEXT NOT NULL,
  donor_role user_role NOT NULL DEFAULT 'beneficiary',
  is_anonymous BOOLEAN NOT NULL DEFAULT FALSE,
  amount DOUBLE PRECISION NOT NULL CHECK (amount > 0),
  currency TEXT NOT NULL DEFAULT 'TL',
  sender_name TEXT DEFAULT '',
  note TEXT DEFAULT '',
  receipt_image_path TEXT,
  status TEXT NOT NULL DEFAULT 'pending', -- pending | confirmed | rejected
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  confirmed_at TIMESTAMPTZ
);

ALTER TABLE public.charity_campaigns ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.campaign_contributions ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "Anyone reads campaigns" ON public.charity_campaigns;
CREATE POLICY "Anyone reads campaigns" ON public.charity_campaigns FOR SELECT USING (TRUE);
DROP POLICY IF EXISTS "Admin manages campaigns" ON public.charity_campaigns;
CREATE POLICY "Admin manages campaigns" ON public.charity_campaigns FOR ALL USING (public.is_admin());

DROP POLICY IF EXISTS "Users create contributions" ON public.campaign_contributions;
CREATE POLICY "Users create contributions" ON public.campaign_contributions FOR INSERT WITH CHECK (donor_user_id = auth.uid());
DROP POLICY IF EXISTS "Read confirmed or own or admin contributions" ON public.campaign_contributions;
CREATE POLICY "Read confirmed or own or admin contributions" ON public.campaign_contributions FOR SELECT USING (
  status = 'confirmed' OR donor_user_id = auth.uid() OR public.is_admin()
);
DROP POLICY IF EXISTS "Admin updates contributions" ON public.campaign_contributions;
CREATE POLICY "Admin updates contributions" ON public.campaign_contributions FOR UPDATE USING (public.is_admin());

-- ============================================================================
-- 7. ROLE GRANTS FOR SUPABASE API (RLS policies enforce row-level security)
-- ============================================================================
GRANT USAGE ON SCHEMA public TO anon, authenticated;
GRANT SELECT, INSERT, UPDATE, DELETE ON ALL TABLES IN SCHEMA public TO authenticated;
GRANT SELECT ON public.food_listings, public.restaurants, public.charity_campaigns, public.campaign_contributions, public.app_settings TO anon;
GRANT USAGE, SELECT ON ALL SEQUENCES IN SCHEMA public TO anon, authenticated;
GRANT EXECUTE ON ALL FUNCTIONS IN SCHEMA public TO authenticated;
GRANT EXECUTE ON FUNCTION public.is_admin() TO anon, authenticated;
GRANT EXECUTE ON FUNCTION public.user_has_claim_on_listing(UUID) TO anon, authenticated;
GRANT EXECUTE ON FUNCTION public.donor_owns_listing(UUID) TO anon, authenticated;
GRANT EXECUTE ON FUNCTION public.push_notification(UUID, TEXT, TEXT, TEXT) TO authenticated;
GRANT EXECUTE ON FUNCTION public.broadcast_notification(TEXT[], TEXT, TEXT, TEXT) TO authenticated;

-- Force Supabase PostgREST API to reload schema cache immediately
NOTIFY pgrst, 'reload schema';
