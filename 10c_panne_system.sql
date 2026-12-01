-- =====================================================================
-- 10c_panne_system.sql  ·  L6 · Panne du site de Laval
-- À exécuter connecté en SYSTEM. Simule la perte du site : le compte du site
-- est verrouillé (plus aucune connexion possible) et ses sessions sont coupées.
-- =====================================================================
ALTER USER site_laval ACCOUNT LOCK;
BEGIN
  FOR k IN (SELECT sid, serial# AS ser FROM v$session WHERE username = 'SITE_LAVAL') LOOP
    BEGIN
      EXECUTE IMMEDIATE 'ALTER SYSTEM KILL SESSION ''' || k.sid || ',' || k.ser || ''' IMMEDIATE';
    EXCEPTION WHEN OTHERS THEN
      IF SQLCODE != -31 THEN RAISE; END IF;   -- ORA-00031 : session marquée pour fermeture (normal)
    END;
  END LOOP;
END;
/
SELECT username, account_status, TO_CHAR(SYSDATE, 'HH24:MI:SS') AS HEURE_PANNE
FROM   dba_users WHERE username = 'SITE_LAVAL';
