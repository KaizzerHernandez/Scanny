  CREATE EXTENSION IF NOT EXISTS pgcrypto;

  DROP TRIGGER IF EXISTS on_auth_user_created ON auth.users;
  DROP FUNCTION IF EXISTS public.handle_new_user() CASCADE;
  DROP FUNCTION IF EXISTS public.record_attendance(UUID, TEXT) CASCADE;
  DROP FUNCTION IF EXISTS public.record_attendance(UUID, TEXT, TEXT) CASCADE;
  DROP FUNCTION IF EXISTS public.record_attendance(BIGINT, TEXT) CASCADE;
  DROP FUNCTION IF EXISTS public.review_officer_request(UUID, TEXT) CASCADE;
  DROP FUNCTION IF EXISTS public.revoke_officer_access(UUID) CASCADE;
  DROP FUNCTION IF EXISTS public.is_student_id_available(TEXT) CASCADE;
  DROP FUNCTION IF EXISTS public.is_admin() CASCADE;
  DROP FUNCTION IF EXISTS public.is_officer_or_admin() CASCADE;
  DROP FUNCTION IF EXISTS public.set_updated_at() CASCADE;
  DROP FUNCTION IF EXISTS public.prevent_client_role_change() CASCADE;

  DROP TABLE IF EXISTS public.attendance CASCADE;
  DROP TABLE IF EXISTS public.officer_requests CASCADE;
  DROP TABLE IF EXISTS public.events CASCADE;
  DROP TABLE IF EXISTS public.students CASCADE;
  DROP TABLE IF EXISTS public.profiles CASCADE;

  CREATE TABLE public.profiles (
    id UUID PRIMARY KEY REFERENCES auth.users(id) ON DELETE CASCADE,
    email TEXT NOT NULL,
    full_name TEXT NOT NULL,
    role TEXT NOT NULL DEFAULT 'student' CHECK (role IN ('student', 'officer', 'admin')),
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
  );

  CREATE TABLE IF NOT EXISTS public.students (
    id UUID PRIMARY KEY REFERENCES public.profiles(id) ON DELETE CASCADE,
    student_id TEXT NOT NULL UNIQUE
      CHECK (student_id ~ '^[0-9]{4}-[0-9]{5}-LQ-[0-9]$'),
    full_name TEXT NOT NULL,
    course TEXT NOT NULL,
    year_level TEXT NOT NULL,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
  );

  CREATE TABLE IF NOT EXISTS public.officer_requests (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    student_profile_id UUID NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
    requested_position TEXT NOT NULL,
    reason TEXT NOT NULL,
    status TEXT NOT NULL DEFAULT 'pending'
      CHECK (status IN ('pending', 'approved', 'rejected', 'revoked')),
    reviewed_by UUID REFERENCES public.profiles(id) ON DELETE SET NULL,
    reviewed_at TIMESTAMPTZ,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
  );

  CREATE TABLE IF NOT EXISTS public.events (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    title TEXT NOT NULL,
    location TEXT NOT NULL,
    description TEXT NOT NULL DEFAULT '',
    event_date DATE NOT NULL,
    start_time TIMESTAMPTZ NOT NULL,
    end_time TIMESTAMPTZ NOT NULL,
    attendance_open_time TIMESTAMPTZ NOT NULL,
    attendance_close_time TIMESTAMPTZ NOT NULL,
    created_by UUID REFERENCES public.profiles(id) ON DELETE SET NULL,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    CHECK (end_time >= start_time),
    CHECK (attendance_close_time >= attendance_open_time)
  );

  CREATE TABLE IF NOT EXISTS public.attendance (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    event_id UUID NOT NULL REFERENCES public.events(id) ON DELETE CASCADE,
    student_profile_id UUID NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
    student_id TEXT NOT NULL,
    recorded_by UUID NOT NULL REFERENCES public.profiles(id) ON DELETE RESTRICT,
    status TEXT NOT NULL DEFAULT 'present' CHECK (status IN ('present')),
    recorded_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    time_out_at TIMESTAMPTZ,
    UNIQUE (event_id, student_profile_id)
  );

  CREATE INDEX IF NOT EXISTS idx_students_student_id ON public.students(student_id);
  CREATE INDEX IF NOT EXISTS idx_officer_requests_student ON public.officer_requests(student_profile_id);
  CREATE INDEX IF NOT EXISTS idx_officer_requests_status ON public.officer_requests(status);
  CREATE INDEX IF NOT EXISTS idx_events_event_date ON public.events(event_date);
  CREATE INDEX IF NOT EXISTS idx_attendance_event_id ON public.attendance(event_id);
  CREATE INDEX IF NOT EXISTS idx_attendance_student_profile_id ON public.attendance(student_profile_id);

  CREATE OR REPLACE FUNCTION public.is_admin()
  RETURNS BOOLEAN
  LANGUAGE SQL
  STABLE
  SECURITY DEFINER
  SET search_path = public
  AS $$
    SELECT EXISTS (
      SELECT 1 FROM public.profiles
      WHERE id = auth.uid() AND role = 'admin'
    );
  $$;

  CREATE OR REPLACE FUNCTION public.is_officer_or_admin()
  RETURNS BOOLEAN
  LANGUAGE SQL
  STABLE
  SECURITY DEFINER
  SET search_path = public
  AS $$
    SELECT EXISTS (
      SELECT 1 FROM public.profiles
      WHERE id = auth.uid() AND role IN ('officer', 'admin')
    );
  $$;

  CREATE OR REPLACE FUNCTION public.set_updated_at()
  RETURNS TRIGGER
  LANGUAGE plpgsql
  AS $$
  BEGIN
    NEW.updated_at = NOW();
    RETURN NEW;
  END;
  $$;

  DROP TRIGGER IF EXISTS trg_profiles_updated_at ON public.profiles;
  CREATE TRIGGER trg_profiles_updated_at
    BEFORE UPDATE ON public.profiles
    FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();

  DROP TRIGGER IF EXISTS trg_students_updated_at ON public.students;
  CREATE TRIGGER trg_students_updated_at
    BEFORE UPDATE ON public.students
    FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();

  DROP TRIGGER IF EXISTS trg_events_updated_at ON public.events;
  CREATE TRIGGER trg_events_updated_at
    BEFORE UPDATE ON public.events
    FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();

  CREATE OR REPLACE FUNCTION public.prevent_client_role_change()
  RETURNS TRIGGER
  LANGUAGE plpgsql
  AS $$
  BEGIN
    IF NEW.role IS DISTINCT FROM OLD.role THEN
      IF auth.uid() IS NOT NULL AND current_setting('app.allow_role_change', true) IS DISTINCT FROM 'true' THEN
        RAISE EXCEPTION 'Role changes are not permitted directly.';
      END IF;
    END IF;
    RETURN NEW;
  END;
  $$;

  DROP TRIGGER IF EXISTS trg_prevent_client_role_change ON public.profiles;
  CREATE TRIGGER trg_prevent_client_role_change
    BEFORE UPDATE ON public.profiles
    FOR EACH ROW EXECUTE FUNCTION public.prevent_client_role_change();

  CREATE OR REPLACE FUNCTION public.handle_new_user()
  RETURNS TRIGGER
  LANGUAGE plpgsql
  SECURITY DEFINER
  SET search_path = public
  AS $$
  DECLARE
    v_student_id TEXT;
    v_full_name TEXT;
    v_course TEXT;
    v_year_level TEXT;
  BEGIN
    v_student_id := UPPER(TRIM(COALESCE(NEW.raw_user_meta_data->>'student_id', '')));
    v_full_name := TRIM(COALESCE(NEW.raw_user_meta_data->>'full_name', ''));
    v_course := TRIM(COALESCE(NEW.raw_user_meta_data->>'course', ''));
    v_year_level := TRIM(COALESCE(NEW.raw_user_meta_data->>'year_level', ''));

    IF v_student_id !~ '^[0-9]{4}-[0-9]{5}-LQ-[0-9]$' THEN
      RAISE EXCEPTION 'Invalid Student ID format. Use 2024-00000-LQ-0.';
    END IF;

    INSERT INTO public.profiles (id, email, full_name, role)
    VALUES (NEW.id, COALESCE(NEW.email, ''), v_full_name, 'student');

    INSERT INTO public.students (id, student_id, full_name, course, year_level)
    VALUES (NEW.id, v_student_id, v_full_name, v_course, v_year_level);

    RETURN NEW;
  END;
  $$;

  DROP TRIGGER IF EXISTS on_auth_user_created ON auth.users;
  CREATE TRIGGER on_auth_user_created
    AFTER INSERT ON auth.users
    FOR EACH ROW EXECUTE FUNCTION public.handle_new_user();

  CREATE OR REPLACE FUNCTION public.record_attendance(
    p_event_id UUID,
    p_student_id TEXT,
    p_action TEXT DEFAULT 'time_in'
  )
  RETURNS JSONB
  LANGUAGE plpgsql
  SECURITY DEFINER
  SET search_path = public
  AS $$
  DECLARE
    v_caller_id UUID;
    v_event RECORD;
    v_student RECORD;
    v_existing RECORD;
    v_normalized_id TEXT;
    v_action TEXT;
  BEGIN
    v_caller_id := auth.uid();
    IF v_caller_id IS NULL OR NOT public.is_officer_or_admin() THEN
      RETURN jsonb_build_object(
        'success', false,
        'code', 'UNAUTHORIZED',
        'message', 'Only approved officers or admins can record attendance.'
      );
    END IF;

    v_action := LOWER(TRIM(COALESCE(p_action, 'time_in')));
    IF v_action NOT IN ('time_in', 'time_out') THEN
      RETURN jsonb_build_object(
        'success', false,
        'code', 'INVALID_ACTION',
        'message', 'Invalid attendance action.'
      );
    END IF;

    SELECT * INTO v_event FROM public.events WHERE id = p_event_id;
    IF NOT FOUND THEN
      RETURN jsonb_build_object(
        'success', false,
        'code', 'EVENT_NOT_FOUND',
        'message', 'Event not found.'
      );
    END IF;

    IF NOW() < v_event.attendance_open_time OR NOW() > v_event.attendance_close_time THEN
      RETURN jsonb_build_object(
        'success', false,
        'code', 'WINDOW_CLOSED',
        'message', 'Attendance is currently closed.'
      );
    END IF;

    v_normalized_id := UPPER(TRIM(COALESCE(p_student_id, '')));
    IF v_normalized_id !~ '^[0-9]{4}-[0-9]{5}-LQ-[0-9]$' THEN
      RETURN jsonb_build_object(
        'success', false,
        'code', 'INVALID_ID',
        'message', 'Invalid Student ID format. Use 2024-00000-LQ-0.'
      );
    END IF;

    SELECT * INTO v_student FROM public.students WHERE student_id = v_normalized_id;
    IF NOT FOUND THEN
      RETURN jsonb_build_object(
        'success', false,
        'code', 'STUDENT_NOT_FOUND',
        'message', 'Student ID not found.'
      );
    END IF;

    SELECT * INTO v_existing
    FROM public.attendance
    WHERE event_id = p_event_id AND student_profile_id = v_student.id;

    IF v_action = 'time_out' THEN
      IF NOT FOUND THEN
        RETURN jsonb_build_object(
          'success', false,
          'code', 'NOT_TIMED_IN',
          'message', 'This student has not timed in yet.',
          'student_name', v_student.full_name,
          'student_id', v_student.student_id
        );
      END IF;

      IF v_existing.time_out_at IS NOT NULL THEN
        RETURN jsonb_build_object(
          'success', false,
          'code', 'ALREADY_TIMED_OUT',
          'message', 'This student has already timed out.',
          'student_name', v_student.full_name,
          'student_id', v_student.student_id
        );
      END IF;

      UPDATE public.attendance
      SET time_out_at = NOW()
      WHERE id = v_existing.id;

      RETURN jsonb_build_object(
        'success', true,
        'code', 'TIMED_OUT',
        'message', 'Time Out successfully recorded!',
        'student_name', v_student.full_name,
        'student_id', v_student.student_id
      );
    END IF;

    IF FOUND THEN
      RETURN jsonb_build_object(
        'success', false,
        'code', 'ALREADY_RECORDED',
        'message', 'This student is already marked present.',
        'student_name', v_student.full_name,
        'student_id', v_student.student_id
      );
    END IF;

    INSERT INTO public.attendance (
      event_id,
      student_profile_id,
      student_id,
      recorded_by,
      status
    ) VALUES (
      p_event_id,
      v_student.id,
      v_student.student_id,
      v_caller_id,
      'present'
    );

    RETURN jsonb_build_object(
      'success', true,
      'code', 'RECORDED',
      'message', 'Time In successfully recorded!',
      'student_name', v_student.full_name,
      'student_id', v_student.student_id
    );
  END;
  $$;

  CREATE OR REPLACE FUNCTION public.review_officer_request(
    p_request_id UUID,
    p_decision TEXT
  )
  RETURNS VOID
  LANGUAGE plpgsql
  SECURITY DEFINER
  SET search_path = public
  AS $$
  DECLARE
    v_req RECORD;
  BEGIN
    IF auth.uid() IS NULL OR NOT public.is_admin() THEN
      RAISE EXCEPTION 'Only the admin can review officer requests.';
    END IF;

    IF p_decision NOT IN ('approved', 'rejected', 'revoked') THEN
      RAISE EXCEPTION 'Invalid decision.';
    END IF;

    SELECT * INTO v_req FROM public.officer_requests WHERE id = p_request_id;
    IF NOT FOUND THEN
      RAISE EXCEPTION 'Officer request not found.';
    END IF;

    UPDATE public.officer_requests
    SET status = p_decision,
        reviewed_by = auth.uid(),
        reviewed_at = NOW()
    WHERE id = p_request_id;

    PERFORM set_config('app.allow_role_change', 'true', true);

    IF p_decision = 'approved' THEN
      UPDATE public.profiles
      SET role = 'officer'
      WHERE id = v_req.student_profile_id AND role = 'student';
    ELSIF p_decision = 'revoked' THEN
      UPDATE public.profiles
      SET role = 'student'
      WHERE id = v_req.student_profile_id AND role = 'officer';
    END IF;
  END;
  $$;

  CREATE OR REPLACE FUNCTION public.revoke_officer_access(
    p_profile_id UUID
  )
  RETURNS VOID
  LANGUAGE plpgsql
  SECURITY DEFINER
  SET search_path = public
  AS $$
  BEGIN
    IF auth.uid() IS NULL OR NOT public.is_admin() THEN
      RAISE EXCEPTION 'Only the admin can revoke officer access.';
    END IF;

    PERFORM set_config('app.allow_role_change', 'true', true);

    UPDATE public.profiles
    SET role = 'student'
    WHERE id = p_profile_id AND role = 'officer';

    UPDATE public.officer_requests
    SET status = 'revoked',
        reviewed_by = auth.uid(),
        reviewed_at = NOW()
    WHERE student_profile_id = p_profile_id AND status = 'approved';
  END;
  $$;

  CREATE OR REPLACE FUNCTION public.is_student_id_available(p_student_id TEXT)
  RETURNS BOOLEAN
  LANGUAGE SQL
  STABLE
  SECURITY DEFINER
  SET search_path = public
  AS $$
    SELECT NOT EXISTS (
      SELECT 1 FROM public.students
      WHERE student_id = UPPER(TRIM(p_student_id))
    );
  $$;

  ALTER TABLE public.profiles ENABLE ROW LEVEL SECURITY;
  ALTER TABLE public.students ENABLE ROW LEVEL SECURITY;
  ALTER TABLE public.officer_requests ENABLE ROW LEVEL SECURITY;
  ALTER TABLE public.events ENABLE ROW LEVEL SECURITY;
  ALTER TABLE public.attendance ENABLE ROW LEVEL SECURITY;

  DROP POLICY IF EXISTS "profiles_select_own_or_staff" ON public.profiles;
  CREATE POLICY "profiles_select_own_or_staff"
    ON public.profiles FOR SELECT
    TO authenticated
    USING (id = auth.uid() OR public.is_officer_or_admin());

  DROP POLICY IF EXISTS "profiles_update_own" ON public.profiles;
  CREATE POLICY "profiles_update_own"
    ON public.profiles FOR UPDATE
    TO authenticated
    USING (id = auth.uid())
    WITH CHECK (id = auth.uid());

  DROP POLICY IF EXISTS "students_select_own_or_staff" ON public.students;
  CREATE POLICY "students_select_own_or_staff"
    ON public.students FOR SELECT
    TO authenticated
    USING (id = auth.uid() OR public.is_officer_or_admin());

  DROP POLICY IF EXISTS "students_update_own" ON public.students;
  CREATE POLICY "students_update_own"
    ON public.students FOR UPDATE
    TO authenticated
    USING (id = auth.uid())
    WITH CHECK (id = auth.uid());

  DROP POLICY IF EXISTS "officer_requests_select_own_or_admin" ON public.officer_requests;
  CREATE POLICY "officer_requests_select_own_or_admin"
    ON public.officer_requests FOR SELECT
    TO authenticated
    USING (student_profile_id = auth.uid() OR public.is_admin());

  DROP POLICY IF EXISTS "officer_requests_insert_own" ON public.officer_requests;
  CREATE POLICY "officer_requests_insert_own"
    ON public.officer_requests FOR INSERT
    TO authenticated
    WITH CHECK (
      student_profile_id = auth.uid()
      AND status = 'pending'
      AND reviewed_by IS NULL
      AND reviewed_at IS NULL
    );

  DROP POLICY IF EXISTS "events_select_authenticated" ON public.events;
  CREATE POLICY "events_select_authenticated"
    ON public.events FOR SELECT
    TO authenticated
    USING (TRUE);

  DROP POLICY IF EXISTS "events_insert_staff" ON public.events;
  CREATE POLICY "events_insert_staff"
    ON public.events FOR INSERT
    TO authenticated
    WITH CHECK (public.is_officer_or_admin());

  DROP POLICY IF EXISTS "events_update_staff" ON public.events;
  CREATE POLICY "events_update_staff"
    ON public.events FOR UPDATE
    TO authenticated
    USING (public.is_officer_or_admin())
    WITH CHECK (public.is_officer_or_admin());

  DROP POLICY IF EXISTS "events_delete_staff" ON public.events;
  CREATE POLICY "events_delete_staff"
    ON public.events FOR DELETE
    TO authenticated
    USING (public.is_officer_or_admin());

  DROP POLICY IF EXISTS "attendance_select_own_or_staff" ON public.attendance;
  CREATE POLICY "attendance_select_own_or_staff"
    ON public.attendance FOR SELECT
    TO authenticated
    USING (student_profile_id = auth.uid() OR public.is_officer_or_admin());

  DO $$
  BEGIN
    IF NOT EXISTS (
      SELECT 1 FROM pg_publication_tables
      WHERE pubname = 'supabase_realtime' AND schemaname = 'public' AND tablename = 'events'
    ) THEN
      ALTER PUBLICATION supabase_realtime ADD TABLE public.events;
    END IF;

    IF NOT EXISTS (
      SELECT 1 FROM pg_publication_tables
      WHERE pubname = 'supabase_realtime' AND schemaname = 'public' AND tablename = 'officer_requests'
    ) THEN
      ALTER PUBLICATION supabase_realtime ADD TABLE public.officer_requests;
    END IF;

    IF NOT EXISTS (
      SELECT 1 FROM pg_publication_tables
      WHERE pubname = 'supabase_realtime' AND schemaname = 'public' AND tablename = 'attendance'
    ) THEN
      ALTER PUBLICATION supabase_realtime ADD TABLE public.attendance;
    END IF;

    IF NOT EXISTS (
      SELECT 1 FROM pg_publication_tables
      WHERE pubname = 'supabase_realtime' AND schemaname = 'public' AND tablename = 'profiles'
    ) THEN
      ALTER PUBLICATION supabase_realtime ADD TABLE public.profiles;
    END IF;
  END $$;

  GRANT USAGE ON SCHEMA public TO anon, authenticated;
GRANT SELECT, UPDATE ON public.profiles TO authenticated;
GRANT SELECT, UPDATE ON public.students TO authenticated;
GRANT SELECT, INSERT ON public.officer_requests TO authenticated;
GRANT SELECT, INSERT, UPDATE, DELETE ON public.events TO authenticated;
GRANT SELECT ON public.attendance TO authenticated;

GRANT EXECUTE ON FUNCTION public.is_student_id_available(TEXT) TO anon, authenticated;
GRANT EXECUTE ON FUNCTION public.record_attendance(UUID, TEXT, TEXT) TO authenticated;
  GRANT EXECUTE ON FUNCTION public.review_officer_request(UUID, TEXT) TO authenticated;
  GRANT EXECUTE ON FUNCTION public.revoke_officer_access(UUID) TO authenticated;

  NOTIFY pgrst, 'reload schema';
