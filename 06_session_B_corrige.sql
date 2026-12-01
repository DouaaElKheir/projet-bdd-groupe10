-- Session B : version CORRIGÉE. Reste bloquée sur le verrou de A, puis voit le panier complet.
SET SERVEROUTPUT ON
DECLARE v NUMBER;
BEGIN
  PKG_COMMANDE.PASSER_COMMANDE(p_id_client => 202, p_id_panier => 900100, p_places => 1,
                               p_id_commande => v);
  COMMIT;
  DBMS_OUTPUT.PUT_LINE('Session B : commande ' || v || ' validée');
EXCEPTION WHEN OTHERS THEN
  ROLLBACK;
  DBMS_OUTPUT.PUT_LINE('Session B : ' || SQLERRM);
END;
/
