-- =====================================================================
--  FICHAJE NUNSTUDIO · Esquema de base de datos para Supabase
--  Pegar entero en Supabase > SQL Editor > New query > Run
-- =====================================================================

-- ---------- Emails autorizados (solo quien esté aquí puede crear cuenta)
create table if not exists public.allowed_emails (
  email text primary key,
  name  text not null,
  role  text not null default 'worker' check (role in ('admin','worker')),
  cfg   jsonb not null default '{}'::jsonb,   -- horario, empresa, vacaciones... se copia al perfil
  pre_abs jsonb not null default '[]'::jsonb -- ausencias ya decididas que se crean al dar de alta
);

-- ---------- Personas (una fila por cuenta)
create table if not exists public.profiles (
  id          uuid primary key references auth.users(id) on delete cascade,
  email       text unique not null,
  name        text not null,
  role        text not null default 'worker' check (role in ('admin','worker')),
  co          text not null default 'Nunstudio',
  works       boolean not null default true,      -- false para la administradora si no ficha
  color       text not null default '#173152',
  vac         int  not null default 22,
  vac_t       text not null default 'hab' check (vac_t in ('hab','nat')),
  vac_ini     jsonb not null default '{}'::jsonb, -- {"2026": 19}
  inv         jsonb not null default '["","8:30-15:30","8:30-15:30","8:30-18:30","8:30-17:30","8:30-15:30",""]'::jsonb,
  ver         jsonb not null default '["","9:00-15:00","8:30-15:00","9:00-18:30","8:30-15:00","8:30-15:00",""]'::jsonb,
  home        jsonb not null default '[0,0,0,0,0,0,0]'::jsonb,
  fri         boolean not null default false,
  bolsa       boolean not null default false,
  bolsa_desde date,
  created_at  timestamptz not null default now()
);

-- ¿Es administradora quien hace la consulta?
create or replace function public.is_admin() returns boolean
language sql stable security definer set search_path = public as $$
  select exists(select 1 from public.profiles where id = auth.uid() and role = 'admin');
$$;

-- Al crear una cuenta: solo si el email está autorizado; crea su perfil
create or replace function public.handle_new_user() returns trigger
language plpgsql security definer set search_path = public as $$
declare a public.allowed_emails;
begin
  select * into a from public.allowed_emails where lower(email) = lower(new.email);
  if not found then
    raise exception 'Este email no está autorizado en la app de fichaje';
  end if;
  insert into public.profiles(id, email, name, role, works)
  values (new.id, lower(new.email), a.name, a.role, a.role <> 'admin')
  on conflict (id) do nothing;
  update public.profiles p set
    co          = coalesce(a.cfg->>'co', p.co),
    works       = coalesce((a.cfg->>'works')::boolean, p.works),
    color       = coalesce(a.cfg->>'color', p.color),
    vac         = coalesce((a.cfg->>'vac')::int, p.vac),
    vac_t       = coalesce(a.cfg->>'vac_t', p.vac_t),
    vac_ini     = coalesce(a.cfg->'vac_ini', p.vac_ini),
    inv         = coalesce(a.cfg->'inv', p.inv),
    ver         = coalesce(a.cfg->'ver', p.ver),
    home        = coalesce(a.cfg->'home', p.home),
    fri         = coalesce((a.cfg->>'fri')::boolean, p.fri),
    bolsa       = coalesce((a.cfg->>'bolsa')::boolean, p.bolsa),
    bolsa_desde = coalesce((a.cfg->>'bolsa_desde')::date, p.bolsa_desde)
  where p.id = new.id;
  insert into public.absences(emp, type, date_from, date_to, note, status)
  select new.id, x->>'type', (x->>'from')::date, (x->>'to')::date, x->>'note', 'Aprobada'
  from jsonb_array_elements(a.pre_abs) x;
  if (a.cfg->>'bolsa_ini') is not null then
    insert into public.adjustments(emp, day, minutes, note)
    values (new.id, current_date, (a.cfg->>'bolsa_ini')::int, 'Saldo inicial');
  end if;
  return new;
end $$;
drop trigger if exists on_auth_user_created on auth.users;
create trigger on_auth_user_created after insert on auth.users
  for each row execute function public.handle_new_user();

-- ---------- Fichajes (no se pueden modificar ni borrar: registro de jornada)
create table if not exists public.punches (
  id         uuid primary key default gen_random_uuid(),
  emp        uuid not null references public.profiles(id) on delete cascade,
  type       text not null check (type in ('in','out','pause','resume')),
  ts         timestamptz not null default now(),
  tasks      text,
  manual     text,          -- motivo si es un fichaje olvidado añadido a mano
  where_     text,          -- Estudio / Teletrabajo
  created_at timestamptz not null default now()
);
create index if not exists punches_emp_ts on public.punches(emp, ts);

-- Un fichaje normal se sella con la hora del servidor; uno olvidado exige motivo
create or replace function public.punch_guard() returns trigger
language plpgsql as $$
begin
  if new.manual is null or btrim(new.manual) = '' then
    new.manual := null;
    new.ts := now();
  end if;
  if new.type = 'out' and not public.is_admin() and (new.tasks is null or btrim(new.tasks) = '') and new.manual is null then
    raise exception 'Al fichar la salida hay que indicar en qué se ha trabajado';
  end if;
  new.created_at := now();
  return new;
end $$;
drop trigger if exists punches_guard on public.punches;
create trigger punches_guard before insert on public.punches
  for each row execute function public.punch_guard();

-- ---------- Ausencias y vacaciones
create table if not exists public.absences (
  id         uuid primary key default gen_random_uuid(),
  emp        uuid not null references public.profiles(id) on delete cascade,
  type       text not null,
  date_from  date not null,
  date_to    date not null,
  h1         text,
  h2         text,
  note       text,
  status     text not null default 'Pendiente' check (status in ('Pendiente','Aprobada','Rechazada')),
  file_path  text,
  file_name  text,
  created_at timestamptz not null default now(),
  check (date_to >= date_from)
);
create index if not exists absences_emp on public.absences(emp, date_from);

-- Una trabajadora solo puede crear solicitudes pendientes y solo puede tocar el justificante
create or replace function public.absence_guard() returns trigger
language plpgsql as $$
begin
  if public.is_admin() then return new; end if;
  if tg_op = 'INSERT' then
    new.status := 'Pendiente';
  else
    if new.status <> old.status or new.type <> old.type or new.date_from <> old.date_from
       or new.date_to <> old.date_to or new.emp <> old.emp then
      raise exception 'Solo la administradora puede cambiar una solicitud';
    end if;
  end if;
  return new;
end $$;
drop trigger if exists absences_guard on public.absences;
create trigger absences_guard before insert or update on public.absences
  for each row execute function public.absence_guard();

-- Calendario común: todas ven quién falta, pero el motivo solo lo ve la persona o la administradora
create or replace function public.team_calendar(d1 date, d2 date)
returns table(id uuid, emp uuid, type text, date_from date, date_to date, h1 text, h2 text, status text)
language sql stable security definer set search_path = public as $$
  select a.id, a.emp,
         case when a.emp = auth.uid() or public.is_admin() then a.type else 'Fuera' end,
         a.date_from, a.date_to,
         case when a.emp = auth.uid() or public.is_admin() then a.h1 end,
         case when a.emp = auth.uid() or public.is_admin() then a.h2 end,
         a.status
  from public.absences a
  where a.date_to >= d1 and a.date_from <= d2
    and auth.uid() is not null
    and (a.status = 'Aprobada' or a.emp = auth.uid() or public.is_admin())
    and (a.h1 is null or a.emp = auth.uid() or public.is_admin());
$$;

-- ---------- Días de cierre (festivos, puentes, días libres)
create table if not exists public.closures (
  id        uuid primary key default gen_random_uuid(),
  date_from date not null,
  date_to   date not null,
  name      text not null,
  check (date_to >= date_from)
);

-- ---------- Quién va al estudio cada viernes
create table if not exists public.fridays (
  day date primary key,
  emp uuid not null references public.profiles(id) on delete cascade
);

-- ---------- Ajustes manuales de la bolsa de horas
create table if not exists public.adjustments (
  id      uuid primary key default gen_random_uuid(),
  emp     uuid not null references public.profiles(id) on delete cascade,
  day     date not null default current_date,
  minutes int  not null,
  note    text not null
);

-- =====================================================================
--  PERMISOS (Row Level Security)
-- =====================================================================
alter table public.allowed_emails enable row level security;
alter table public.profiles      enable row level security;
alter table public.punches       enable row level security;
alter table public.absences      enable row level security;
alter table public.closures      enable row level security;
alter table public.fridays       enable row level security;
alter table public.adjustments   enable row level security;

do $$ declare t text; begin
  foreach t in array array['allowed_emails','profiles','punches','absences','closures','fridays','adjustments'] loop
    execute format('drop policy if exists p_admin on public.%I', t);
    execute format('create policy p_admin on public.%I for all to authenticated using (public.is_admin()) with check (public.is_admin())', t);
  end loop;
end $$;

-- Perfiles: todas ven los nombres y horarios del equipo (hace falta para el calendario)
drop policy if exists p_read on public.profiles;
create policy p_read on public.profiles for select to authenticated using (true);

-- Fichajes: cada una ve y crea solo los suyos; nadie (salvo la administradora) los cambia
drop policy if exists p_own_read on public.punches;
create policy p_own_read on public.punches for select to authenticated using (emp = auth.uid());
drop policy if exists p_own_ins on public.punches;
create policy p_own_ins on public.punches for insert to authenticated with check (emp = auth.uid());

-- Ausencias: cada una ve, pide y anula (si sigue pendiente) solo las suyas
drop policy if exists p_own_read on public.absences;
create policy p_own_read on public.absences for select to authenticated using (emp = auth.uid());
drop policy if exists p_own_ins on public.absences;
create policy p_own_ins on public.absences for insert to authenticated with check (emp = auth.uid());
drop policy if exists p_own_upd on public.absences;
create policy p_own_upd on public.absences for update to authenticated using (emp = auth.uid()) with check (emp = auth.uid());
drop policy if exists p_own_del on public.absences;
create policy p_own_del on public.absences for delete to authenticated using (emp = auth.uid() and status = 'Pendiente');

-- Cierres y viernes: lectura para todas
drop policy if exists p_read on public.closures;
create policy p_read on public.closures for select to authenticated using (true);
drop policy if exists p_read on public.fridays;
create policy p_read on public.fridays for select to authenticated using (true);

-- Bolsa de horas: cada una ve sus ajustes
drop policy if exists p_own_read on public.adjustments;
create policy p_own_read on public.adjustments for select to authenticated using (emp = auth.uid());

-- =====================================================================
--  JUSTIFICANTES (almacenamiento privado)
-- =====================================================================
insert into storage.buckets (id, name, public)
values ('justificantes', 'justificantes', false)
on conflict (id) do nothing;

drop policy if exists just_own_ins on storage.objects;
create policy just_own_ins on storage.objects for insert to authenticated
  with check (bucket_id = 'justificantes' and (storage.foldername(name))[1] = auth.uid()::text);
drop policy if exists just_read on storage.objects;
create policy just_read on storage.objects for select to authenticated
  using (bucket_id = 'justificantes' and ((storage.foldername(name))[1] = auth.uid()::text or public.is_admin()));
drop policy if exists just_admin_del on storage.objects;
create policy just_admin_del on storage.objects for delete to authenticated
  using (bucket_id = 'justificantes' and public.is_admin());
-- Permisos de acceso de la app a las tablas (los proyectos nuevos de Supabase
-- ya no los dan automáticamente). Las reglas de quién ve qué siguen en RLS.
grant usage on schema public to authenticated;
grant select, insert, update, delete on all tables in schema public to authenticated;
grant execute on all functions in schema public to authenticated;
alter default privileges in schema public grant select, insert, update, delete on tables to authenticated;
alter default privileges in schema public grant execute on functions to authenticated;
