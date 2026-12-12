-- Permisos de acceso de la app a las tablas (los proyectos nuevos de Supabase
-- ya no los dan automáticamente). Las reglas de quién ve qué siguen en RLS.
grant usage on schema public to authenticated;
grant select, insert, update, delete on all tables in schema public to authenticated;
grant execute on all functions in schema public to authenticated;
alter default privileges in schema public grant select, insert, update, delete on tables to authenticated;
alter default privileges in schema public grant execute on functions to authenticated;
