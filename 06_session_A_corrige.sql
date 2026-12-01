-- Session A : version CORRIGÉE (SELECT ... FOR UPDATE sur le panier), même pause de 20 s.
SET SERVEROUTPUT ON
DECLARE v NUMBER;
BEGIN
  PKG_COMMANDE.PASSER_COMMANDE(p_id_client => 101, p_id_panier => 900100, p_places => 1,
                               p_id_commande => v, p_pause => 20);
  COMMIT;
  DBMS_OUTPUT.PUT_LINE('Session A : commande ' || v || ' validée');
END;
/
