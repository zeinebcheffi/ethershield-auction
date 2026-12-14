# Finding : Front-running sur enchère ouverte

## Description
Dans OpenAuction, le montant de chaque offre (bid) est visible dans le mempool
avant son inclusion dans un bloc. Un attaquant peut copier l'offre d'une victime
et surenchérir avec un gas price plus élevé pour être inclus en premier.

## Sévérité
Moyenne. L'attaque ne vole pas directement de fonds, mais permet à l'attaquant
de remporter l'enchère au prix d'une simple surenchère.

## Impact
La victime voit son offre refusée (« Offre trop basse ») alors qu'elle a joué
correctement. L'attaquant obtient l'objet au prix de la surenchère.

## Cause racine
bid() expose le montant en clair dans la transaction. Aucune protection ne masque
l'offre avant son inclusion dans un bloc.

## Preuve
- Test : test_Exploit_FrontRunning (test/auction/front-running/FrontRunning.t.sol), PASS
- Script Anvil : script/attacks/FrontRunning.s.sol, Eve devient meilleur enchérisseur

## Correctif
SealedAuction (src/auction/patched/SealedAuction.sol) : enchère scellée en
commit-reveal. L'offre est un hash qui inclut l'adresse de l'enchérisseur.
Test : test_Fixed_FrontRunning, PASS.

## Résultat Slither
Slither 0.11.6, 102 détecteurs, 10 alertes au total (hors lib, test, script).

- Version vulnérable (OpenAuction) : 3 alertes
  - block-timestamp (2) : comparaisons sur endTime dans endAuction et cancelAuction. Bruit.
  - low-level-calls (1) : call{value} dans withdraw(), protégé par CEI et require(ok).
- Version corrigée (SealedAuction) : 6 alertes
  - block-timestamp (5) : comparaisons sur les phases commit, reveal, fin et annulation. Bruit.
  - low-level-calls (1) : call{value} dans withdraw(), protégé par CEI et require(ok).
- Héritée de AuctionBase (Zeineb) : 1 alerte block-timestamp dans bid(), hors de ma partie.
- Aucune alerte de reentrancy : le CEI protège les remboursements.
- Aucune alerte sur la course dans le mempool : Slither n'a pas de détecteur front-running.
  L'absence d'alerte sur ce point est attendue et ne prouve pas que le code est sûr.

## Limites résiduelles
- Le dépôt minimum (reservePrice) révèle un ordre de grandeur de l'offre.
- Le dernier à révéler voit toutes les offres précédentes et peut surenchérir juste au-dessus.
- Un enchérisseur qui ne révèle pas n'est pas pénalisé.