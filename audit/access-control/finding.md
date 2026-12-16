# Faille : Access control absent (endAuction, setFee, setFeeRecipient)

- **Contrat concerné** : `src/auction/vulnerable/AdminAuction.sol`
- **Correctif** : `src/auction/patched/AdminAuctionSecure.sol`
- **Sévérité** : Critique

## Description
Trois fonctions sensibles n'ont aucune restriction d'appelant :
- `endAuction(id)` : n'importe qui clôture n'importe quelle enchère, à tout moment (même avant `endTime`).
- `setFee(bps)` : n'importe qui fixe les frais, jusqu'à 100 %.
- `setFeeRecipient(addr)` : n'importe qui se désigne destinataire des frais.

## Impact
- **Vol du produit des ventes** : `setFeeRecipient(lui)` + `setFee(100 %)` + clôture → tout le prix gagnant part chez l'attaquant au lieu du vendeur.
- **Clôture anticipée** : l'attaquant mise bas puis clôture aussitôt et gagne au prix plancher.

## Cause racine
Absence de contrôle d'accès (`require`/modifier) sur des fonctions d'administration et de cycle de vie.

## Preuve (test)
`test/auction/access-control/AccessControl.t.sol` :
- `test_Exploit_StealFees` : l'attaquant détourne 100 % des frais et encaisse les 10 ETH d'une vente ; le vendeur reçoit 0.
- `test_Exploit_AnyoneEndsEarly` : un tiers clôture avant `endTime`.

> ⚠️ Point d'audit : **Slither ne détecte PAS cette faille** (règle métier, pas motif syntaxique). Seul `missing-zero-check` sur `setFeeRecipient` apparaît. Faux négatif typique : l'access control manquant se trouve par **revue manuelle + tests**.

## Correctif
Dans `AdminAuctionSecure` : **`AccessControl`** d'OpenZeppelin (`ADMIN_ROLE` sur `setFee`/`setFeeRecipient`), **`endAuction`** réservé au vendeur/admin et seulement après `endTime`, **plafond `MAX_FEE_BPS = 1000`** (10 %), zero-check sur `setFeeRecipient`, events sur chaque changement.

## Résultat de validation
`test/auction/access-control/AccessControlFixed.t.sol` :
- `test_Fixed_StealFeesBlocked` : `stealFees()` revert (rôle manquant).
- `test_Fixed_AnyoneEndsEarlyBlocked` : clôture par un tiers, ou avant `endTime`, revert.
- `test_Fixed_FeeCapEnforced` : impossible de dépasser 10 %.
- `test_Fixed_NormalSettlement` : clôture normale après `endTime` (non-régression).
- Fuzz + `invariant_FeeCap` confirment sur des milliers d'entrées.

## Limites résiduelles
`ADMIN_ROLE` reste un point de confiance (un admin compromis garde ses pouvoirs, dans la limite du plafond). Une gouvernance multisig serait l'étape suivante.