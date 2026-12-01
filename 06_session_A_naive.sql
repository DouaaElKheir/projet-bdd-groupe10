-- Session A (feuille G10-coop) : version NAÏVE. Lit la place libre, attend 20 s, réserve.
-- Pendant les 20 s, lancer 06_session_B_naive.sql dans la feuille non partagée.
SET SERVEROUTPUT ON
DECLARE v NUMBER;
BEGIN
  PKG_COMMANDE.PASSER_COMMANDE_NAIVE(p_id_client => 101, p_id_panier => 900100, p_places => 1,
                                     p_id_commande => v, p_pause => 20);
  COMMIT;
  DBMS_OUTPUT.PUT_LINE('Session A : commande ' || v || ' validée');
END;
/
