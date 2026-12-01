-- =====================================================================
-- 10e_reprise_system.sql  ·  L6 · Retour du site de Laval
-- À exécuter connecté en SYSTEM.
-- =====================================================================
ALTER USER site_laval ACCOUNT UNLOCK;
SELECT username, account_status, TO_CHAR(SYSDATE, 'HH24:MI:SS') AS HEURE_REPRISE
FROM   dba_users WHERE username = 'SITE_LAVAL';
