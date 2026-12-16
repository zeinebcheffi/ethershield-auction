# Faille : Reentrancy sur withdraw()

- **Contrat concerné** : `src/auction/vulnerable/AdminAuction.sol` (fonction `withdraw`)
- **Correctif** : `src/auction/patched/AdminAuctionSecure.sol`
- **Sévérité** : Critique

## Description
`withdraw()` envoie l'ETH dû à l'appelant **avant** de remettre son solde `pendingReturns` à zéro. L'appel `msg.sender.call{value: amount}("")` redonne la main à l'appelant ; si c'est un contrat, sa fonction `receive()` peut rappeler `withdraw()` alors que son solde est encore affiché comme non nul.

## Impact
Un enchérisseur malveillant ayant un remboursement en attente se fait payer plusieurs fois et **vide tout l'ETH du contrat**, qui détient les fonds de toutes les enchères. Perte totale des fonds.

## Cause racine
Non-respect du schéma **Checks-Effects-Interactions** : l'interaction externe (envoi d'ETH) a lieu avant la mise à jour de l'état.

## Preuve (test)
`test/auction/reentrancy/Reentrancy.t.sol::test_Exploit_Reentrancy` : l'attaquant `ReentrancyAttacker` mise 1 ETH, se fait surenchérir (crédit de 1 ETH), puis `attack()` déclenche la boucle de rappel et retire les **3 ETH** du contrat. Le test passe. Slither signale `reentrancy-eth` et `reentrancy-events` sur `withdraw()`.

## Correctif
Dans `AdminAuctionSecure` : **Checks-Effects-Interactions** (`pendingReturns[msg.sender] = 0` AVANT l'envoi), **`ReentrancyGuard`** d'OpenZeppelin (`nonReentrant`), et `emit` avant l'interaction externe.

## Résultat de validation
- `ReentrancyFixed.t.sol::test_Fixed_ReentrancyBlocked` : la même attaque **revert**, aucun ETH volé.
- `test_Fixed_NormalWithdrawWorks` : retrait honnête toujours fonctionnel (non-régression).
- Slither ne signale plus `reentrancy-eth` ni `reentrancy-events` sur `AdminAuctionSecure`.
- `invariant_Solvency` : sur 128 000 appels aléatoires, le contrat détient toujours au moins la somme des remboursements dus.

## Limites résiduelles
Slither continue de signaler `low-level-calls` sur `withdraw()` : l'usage de `.call` est volontaire (recommandé pour transférer de l'ETH) et ici sécurisé par CEI + guard.