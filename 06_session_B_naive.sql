-- Session B (feuille NON PARTAGÉE) : version NAÏVE, sans pause.
SET SERVEROUTPUT ON
DECLARE v NUMBER;
BEGIN
  PKG_COMMANDE.PASSER_COMMANDE_NAIVE(p_id_client => 202, p_id_panier => 900100, p_places => 1,
                                     p_id_commande => v);
  COMMIT;
  DBMS_OUTPUT.PUT_LINE('Session B : commande ' || v || ' validée');
END;
/
