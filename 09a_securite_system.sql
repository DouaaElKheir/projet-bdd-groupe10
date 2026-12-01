-- =====================================================================
-- 09a_securite_system.sql  ·  L5 · Sécurité  ·  Groupe 10
-- À exécuter connecté en SYSTEM (connexion G10-system), après 08_performance.sql.
-- Crée les comptes de démonstration (mots de passe de TP, usage local) :
--   AGENT_ANGERS, AGENT_LAVAL, AGENT_LEMANS : agents d'accueil d'un site
--   ANALYSTE_SIEGE                         : analyste du siège (statistiques)
-- Les politiques VPD sont posées ensuite par 09c (en SYSTEM).
-- =====================================================================
BEGIN
  FOR u IN (SELECT username FROM dba_users
            WHERE username IN ('AGENT_ANGERS','AGENT_LAVAL','AGENT_LEMANS','ANALYSTE_SIEGE')) LOOP
    EXECUTE IMMEDIATE 'DROP USER ' || u.username || ' CASCADE';
  END LOOP;
END;
/
CREATE USER agent_angers   IDENTIFIED BY "agent"    DEFAULT TABLESPACE USERS;
CREATE USER agent_laval    IDENTIFIED BY "agent"    DEFAULT TABLESPACE USERS;
CREATE USER agent_lemans   IDENTIFIED BY "agent"    DEFAULT TABLESPACE USERS;
CREATE USER analyste_siege IDENTIFIED BY "analyste" DEFAULT TABLESPACE USERS;
GRANT CREATE SESSION TO agent_angers, agent_laval, agent_lemans, analyste_siege;

SELECT username, account_status FROM dba_users
WHERE  username IN ('AGENT_ANGERS','AGENT_LAVAL','AGENT_LEMANS','ANALYSTE_SIEGE')
ORDER  BY username;

