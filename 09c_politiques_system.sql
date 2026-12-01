-- =====================================================================
-- 09c_politiques_system.sql  ·  L5 · Sécurité par ligne et masquage (VPD)
-- À exécuter connecté en SYSTEM, après 09b_securite.sql.
-- SYSTEM peut appeler DBMS_RLS (rôle DBA) ; COOP n'a pas ce droit et SYSTEM ne
-- peut pas le lui transmettre (ORA-01031 rencontré, voir journal).
-- Les fonctions de politique appartiennent à COOP (PKG_SECURITE).
-- =====================================================================
BEGIN
  FOR p IN (SELECT object_name, policy_name FROM dba_policies
            WHERE  object_owner = 'COOP' AND policy_name IN ('POL_COMMANDE_SITE','POL_CLIENT_MASQUE')) LOOP
    DBMS_RLS.DROP_POLICY('COOP', p.object_name, p.policy_name);
  END LOOP;

  -- Sécurité par ligne : un agent ne lit que les commandes de son site
  DBMS_RLS.ADD_POLICY(
    object_schema   => 'COOP', object_name => 'COMMANDE', policy_name => 'POL_COMMANDE_SITE',
    function_schema => 'COOP', policy_function => 'PKG_SECURITE.FILTRE_COMMANDE',
    statement_types => 'SELECT');

  -- Masquage : EMAIL et TELEPHONE à NULL pour les clients des autres sites
  DBMS_RLS.ADD_POLICY(
    object_schema   => 'COOP', object_name => 'CLIENT', policy_name => 'POL_CLIENT_MASQUE',
    function_schema => 'COOP', policy_function => 'PKG_SECURITE.MASQUE_CLIENT',
    statement_types => 'SELECT',
    sec_relevant_cols     => 'EMAIL,TELEPHONE',
    sec_relevant_cols_opt => DBMS_RLS.ALL_ROWS);
END;
/

SELECT object_name, policy_name, function, sel, enable
FROM   dba_policies WHERE object_owner = 'COOP' ORDER BY object_name;
