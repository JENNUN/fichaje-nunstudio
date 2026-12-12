-- =====================================================================
--  FICHAJE NUNSTUDIO · Equipo, festivos y diciembre 2026
--  Ejecutar DESPUÉS de 01-esquema.sql
--  Pega entero en Supabase > SQL Editor > Run
--  Cada persona solo podrá crear su cuenta con el email que pongas aquí.
-- =====================================================================

insert into public.allowed_emails(email, name, role, cfg, pre_abs) values
('j.nunez.fernandez@gmail.com', 'Jennifer', 'admin',
 '{"works": false, "color": "#173152"}', '[]'),

('raisapineiroherbello@gmail.com', 'Raisa', 'worker',
 '{"co":"Nunstudio","color":"#ca2330","vac":22,"vac_t":"hab","vac_ini":{"2026":19},
   "inv":["","8:30-15:30","8:30-15:30","8:30-18:30","8:30-17:30","8:30-15:30",""],
   "ver":["","9:00-15:00","8:30-15:00","9:00-18:30","8:30-15:00","8:30-15:00",""],
   "home":[0,0,1,0,0,0,0],"fri":true}',
 '[{"type":"Vacaciones","from":"2026-12-28","to":"2026-12-30","note":"Navidad"}]'),

('saramourep@gmail.com', 'Sara', 'worker',
 '{"co":"Nunstudio","color":"#173152","vac":22,"vac_t":"hab","vac_ini":{"2026":19},
   "inv":["","8:30-15:30","8:30-15:30","8:30-18:30","8:30-17:30","8:30-15:30",""],
   "ver":["","9:00-15:00","8:30-15:00","9:00-18:30","8:30-15:00","8:30-15:00",""],
   "home":[0,0,0,0,0,0,0],"fri":true}',
 '[{"type":"Vacaciones","from":"2026-12-28","to":"2026-12-30","note":"Navidad"}]'),

('larus.riobo@gmail.com', 'Lara', 'worker',
 '{"co":"Nunstudio","color":"#3f7fb0","vac":22,"vac_t":"hab","vac_ini":{"2026":19},
   "inv":["","10:00-14:00","10:00-14:00","10:00-14:00","10:00-14:00","10:00-14:00",""],
   "ver":["","10:00-14:00","10:00-14:00","10:00-14:00","10:00-14:00","10:00-14:00",""],
   "home":[0,0,0,0,0,0,0],"fri":true,"bolsa":true,"bolsa_desde":"2026-12-14","bolsa_ini":0}',
   -- bolsa_ini: minutos de saldo inicial (negativo si debe). Ej.: -150 = debe 2 h 30
 '[{"type":"Vacaciones","from":"2026-12-28","to":"2026-12-30","note":"Navidad"}]'),

('nataliacontacttc@gmail.com', 'Natalia', 'worker',
 '{"co":"Aostudio","color":"#7a5aa6","vac":30,"vac_t":"nat","vac_ini":{"2026":27},
   "inv":["","16:00-20:00","10:00-14:00","10:00-14:00","16:00-20:00","10:00-14:00",""],
   "ver":["","16:00-20:00","10:00-14:00","10:00-14:00","16:00-20:00","10:00-14:00",""],
   "home":[1,1,1,1,1,1,1],"fri":false}',
 '[{"type":"Vacaciones","from":"2026-12-28","to":"2026-12-30","note":"Navidad"}]')
on conflict (email) do update set name = excluded.name, role = excluded.role, cfg = excluded.cfg, pre_abs = excluded.pre_abs;

-- Días de cierre
insert into public.closures(date_from, date_to, name) values
('2026-12-07','2026-12-07','Estudio cerrado (puente)'),
('2026-12-08','2026-12-08','Inmaculada'),
('2026-12-24','2026-12-24','Día libre concedido por la empresa'),
('2026-12-25','2026-12-25','Navidad'),
('2026-12-31','2026-12-31','Día libre concedido por la empresa'),
('2027-01-01','2027-01-01','Año Nuevo'),
('2027-01-06','2027-01-06','Reyes'),
('2027-02-09','2027-02-09','Martes de Carnaval (local Lugo)'),
('2027-03-19','2027-03-19','San José'),
('2027-03-25','2027-03-25','Jueves Santo'),
('2027-03-26','2027-03-26','Viernes Santo'),
('2027-05-01','2027-05-01','Día del Trabajo'),
('2027-05-17','2027-05-17','Día das Letras Galegas'),
('2027-10-05','2027-10-05','San Froilán (local Lugo)'),
('2027-10-12','2027-10-12','Fiesta Nacional'),
('2027-11-01','2027-11-01','Todos los Santos'),
('2027-12-06','2027-12-06','Constitución'),
('2027-12-08','2027-12-08','Inmaculada'),
('2027-12-25','2027-12-25','Navidad');
