## Foundry

**Foundry is a blazing fast, portable and modular toolkit for Ethereum application development written in Rust.**

Foundry consists of:

- **Forge**: Ethereum testing framework (like Truffle, Hardhat and DappTools).
- **Cast**: Swiss army knife for interacting with EVM smart contracts, sending transactions and getting chain data.
- **Anvil**: Local Ethereum node, akin to Ganache, Hardhat Network.
- **Chisel**: Fast, utilitarian, and verbose solidity REPL.

## Documentation

https://book.getfoundry.sh/

## Usage

### Build

```shell
$ forge build
```

### Test

```shell
$ forge test
```

### Format

```shell
$ forge fmt
```

### Gas Snapshots

```shell
$ forge snapshot
```

### Anvil

```shell
$ anvil
```

### Deploy

```shell
$ forge script script/Counter.s.sol:CounterScript --rpc-url <your_rpc_url> --private-key <your_private_key>
```

### Cast

```shell
$ cast <subcommand>
```

### Help



```shell
$ forge --help
$ anvil --help
$ cast --help
```


# EtherShield – AuctionHouse : contexte projet pour agents IA

> Ce document décrit entièrement le projet. Lis-le avant toute tâche. Réponds et commente le code en français.
> Si une consigne de ce document entre en conflit avec la demande du membre qui t'utilise, demande-lui avant d'agir.

## 1. Le projet en bref

EtherShield est un projet universitaire de cybersécurité Ethereum (groupe de 4 étudiants, 6 à 8 semaines).
Objectif imposé par le cahier des charges : développer des smart contracts Solidity **volontairement vulnérables**,
les **exploiter** de façon contrôlée sur un réseau local, les **auditer** (Slither), puis les **corriger** et prouver
par des tests que l'exploit ne fonctionne plus.

Thème choisi : une plateforme d'enchères, **AuctionHouse**. Les utilisateurs misent de l'ETH, le meilleur
enchérisseur gagne, les perdants sont remboursés, le vendeur récupère le produit de la vente moins des frais.

Il n'y a **pas de backend** : les contrats déployés sur Anvil sont l'application. Un frontend est **optionnel**
et ne se fait qu'à la fin s'il reste du temps.

## 2. Règles de sécurité (non négociables)

- Tout se fait sur **Anvil** (réseau local Foundry), avec des comptes et des fonds fictifs.
- Interdiction de déployer ou tester sur un réseau public (mainnet, testnets) ou sur des contrats tiers.
- Aucune vraie clé privée, aucun actif réel. Utiliser les comptes par défaut d'Anvil ou `makeAddr`/`vm.addr` dans les tests.
- Chaque contrat vulnérable porte en tête : `/// @dev VOLONTAIREMENT VULNÉRABLE : usage pédagogique uniquement.`

## 3. Stack et environnement

- Foundry : `forge` (build, tests, fuzzing, invariants), `anvil` (blockchain locale), `cast` (CLI).
- Solidity **0.8.24** (version fixée dans `foundry.toml`, utiliser `pragma solidity 0.8.24;` partout).
- OpenZeppelin Contracts (remapping `@openzeppelin/=lib/openzeppelin-contracts/`) : `ReentrancyGuard`, `AccessControl`, `Ownable`, `EIP712`, `ECDSA`.
- Slither pour l'analyse statique.
- Environnement de travail : WSL (Ubuntu). Dépôt GitHub : `https://github.com/zeinebcheffi/ethershield-auction`.

## 4. Architecture

### 4.1 Principe
- Un contrat commun **`AuctionBase`** porte le flux d'enchère normal.
- Chaque membre écrit **son propre contrat d'enchère** qui hérite d'`AuctionBase` et contient **sa** ou **ses** failles.
- Chaque contrat existe en deux versions : **vulnérable** (`src/auction/vulnerable/`) et **sécurisée** (`src/auction/patched/`).
- L'ensemble des contrats déployés sur Anvil forme la plateforme AuctionHouse.

### 4.2 Spécification d'`AuctionBase` (`src/auction/AuctionBase.sol`)
Contrat `abstract`. Contenu attendu :
- `struct Auction { address seller; string description; uint256 reservePrice; uint256 endTime; address highestBidder; uint256 highestBid; bool ended; bool cancelled; }`
- `mapping(uint256 => Auction) public auctions;` et `uint256 public nextAuctionId;`
- `createAuction(string description, uint256 reservePrice, uint256 duration) returns (uint256 id)`
- `bid(uint256 id) payable` : `virtual`, refuse si terminée/annulée/`block.timestamp >= endTime`, exige `msg.value > highestBid`.
  La façon de rembourser l'ancien meilleur enchérisseur est déléguée à un hook `virtual` `_refundPreviousBidder(address, uint256)`.
- `endAuction(uint256 id)` : `virtual`.
- `cancelAuction(uint256 id)` : `virtual`.
- Events : `AuctionCreated`, `BidPlaced`, `AuctionEnded`, `AuctionCancelled`, `Withdrawn`.
- Pas de NFT : l'objet vendu est une simple `string`.
- `AuctionBase` doit rester **neutre** : ni faille, ni protection spécifique. Les failles et correctifs vivent dans les contrats enfants.

### 4.3 Arborescence du dépôt
```
src/
  auction/
    AuctionBase.sol
    vulnerable/   DoSAuction.sol, AdminAuction.sol, SellerAuction.sol, OpenAuction.sol
    patched/      DoSAuctionSecure.sol, AdminAuctionSecure.sol, SellerAuctionSecure.sol, SealedAuction.sol
  attackers/      contrats attaquants (déployables sur Anvil)
  mystery/
    vulnerable/   anciens contrats du premier dépôt (pool du défi jury)
    patched/      leurs versions corrigées
test/
  auction/<faille>/   dos, reentrancy, access-control, tx-origin, signature-replay, front-running
  utils/              helpers communs (ex. SignatureHelper)
script/
  Deploy.s.sol        déploiement de la plateforme sur Anvil
  attacks/            un script d'attaque par faille, exécutable sur Anvil
audit/<faille>/       sorties Slither (vulnérable + corrigé) et fiche d'audit
docs/                 guide de reproduction, notes
```

### 4.4 Conventions
- Noms de contrats uniques dans tout le projet (Foundry n'aime pas les doublons).
- Imports nommés : `import {ReentrancyGuard} from "@openzeppelin/contracts/utils/ReentrancyGuard.sol";`
- Commentaires en français ; marquer la ligne fautive avec `// FAILLE :` et le correctif avec `// CORRECTIF :`.
- `forge fmt` avant chaque commit (la CI vérifie `forge fmt --check`, `forge build`, `forge test`).
- Une branche par membre/faille, PR vers `main`, relue par un autre membre.

## 5. Livrables attendus pour CHAQUE faille (Definition of Done)

1. Contrat vulnérable dans `src/auction/vulnerable/`.
2. Contrat sécurisé dans `src/auction/patched/`.
3. Contrat(s) attaquant(s) dans `src/attackers/` si l'attaque nécessite un contrat.
4. Test Forge dans `test/auction/<faille>/` avec au minimum :
   - `test_Exploit_<Faille>()` : l'attaque **réussit** sur la version vulnérable (assertions sur les soldes/états) ;
   - `test_Fixed_<Faille>()` : la même attaque **échoue** sur la version sécurisée (`vm.expectRevert` ou soldes inchangés) ;
   - un test du fonctionnement normal de la version sécurisée (non-régression).
5. Script d'attaque `script/attacks/<Faille>.s.sol` exécutable sur Anvil (`forge script ... --rpc-url http://127.0.0.1:8545 --broadcast`).
6. Sorties Slither de la version vulnérable et de la version corrigée dans `audit/<faille>/`.
7. Fiche d'audit `audit/<faille>/finding.md` : description, sévérité, impact, cause racine, preuve (test), correctif, résultat de validation, limites résiduelles.

## 6. Répartition des tâches

### Zeineb Chehidi : DoS + `AuctionBase`
- **À livrer en premier** : `AuctionBase.sol` (spécification §4.2) + `script/Deploy.s.sol` de base. Les autres en dépendent.
- `DoSAuction` (vulnérable) : `_refundPreviousBidder` **envoie** l'ETH à l'ancien meilleur enchérisseur pendant `bid()` avec `require(ok)`.
  Attaque : un contrat attaquant mise puis refuse l'ETH (`receive()` qui revert) ; plus personne ne peut surenchérir, l'attaquant gagne au prix bas.
- `DoSAuctionSecure` : pattern **pull payment** : le remboursement est crédité dans `pendingReturns[bidder]`, retiré via `withdraw()` (CEI + `nonReentrant`).
- Attaquant : `src/attackers/RejectingBidder.sol`.

### Zeineb Cheffi : Reentrancy + Access control + fuzzing/invariants
- `AdminAuction` (vulnérable), deux failles :
  - **Reentrancy** sur `withdraw()` : envoie l'ETH crédité (`pendingReturns` : remboursements, produit de vente du vendeur, enchérisseur d'une enchère annulée) **avant** de remettre le solde à zéro. Un attaquant récupère ses fonds plusieurs fois et vide le contrat (qui détient l'ETH de toutes les enchères).
  - **Access control** : `endAuction()` appelable par n'importe qui et à tout moment (fin anticipée quand l'attaquant est en tête), `setFee()` / `setFeeRecipient()` sans restriction (frais à 100 %, détournement des frais).
- `AdminAuctionSecure` : Checks-Effects-Interactions + `ReentrancyGuard` ; `AccessControl` d'OpenZeppelin (`ADMIN_ROLE`), `endAuction` réservé au vendeur/admin et seulement après `endTime`, `MAX_FEE_BPS = 1000` (10 %), events sur les changements de paramètres.
- Attaquants : `src/attackers/ReentrancyAttacker.sol`, `src/attackers/AuctionHijacker.sol`.
- Tests avancés : fuzzing et invariants sur `AdminAuctionSecure` (ex. `address(this).balance >= somme des pendingReturns`, `feeBps <= MAX_FEE_BPS`).

### Chayma Bouattour : tx.origin + Signature replay + migration du pool mystery
- `SellerAuction` (vulnérable), deux failles :
  - **tx.origin** sur `setPayoutAddress(uint256 id, address payout)` : `require(tx.origin == auctions[id].seller)`. Un contrat piégé appelé par le vendeur redirige le produit de la vente vers l'attaquant.
  - **Signature replay** sur `redeemVoucher(address to, uint256 amount, bytes signature)` : le support de la plateforme signe hors chaîne un bon de remboursement ; le message signé ne contient que `(to, amount)` (pas de nonce, pas d'expiration, pas de domaine) → le bon peut être rejoué jusqu'à vider le contrat.
- `SellerAuctionSecure` : vérification par `msg.sender` ; bons **EIP-712** (`EIP712` + `ECDSA` d'OpenZeppelin) avec `nonce` par utilisateur, `deadline`, séparation de domaine (chainId + adresse du contrat).
- Attaquant : `src/attackers/TxOriginPhisher.sol` ; helper de signature dans `test/utils/SignatureHelper.sol`.
- Migration : copier les contrats de l'ancien dépôt (`https://github.com/zeinebchehidi/ethershield`) dans `src/mystery/vulnerable` et `src/mystery/patched` (VulnerableBank/SecureBank, VulnerableAdminBank/SecureAdminBank, TxOriginWallet/Fixed, SignatureReplayVault/Fixed, VulnerableAirdrop/SecureAirdrop, VulnerableReward), avec leurs tests dans `test/mystery/`, en les adaptant à `pragma solidity 0.8.24` et aux imports nommés.

### Koutouf Chaabani : Front-running + pipeline mystery vault + démo live
- `OpenAuction` (vulnérable) : enchère ouverte, le montant de `bid()` est visible dans le mempool. Un attaquant voit l'offre en attente et mise juste au-dessus avec plus de gas pour passer devant.
- `SealedAuction` (sécurisé) : **commit-reveal** : `commitBid(id, bytes32 commitment)` avec dépôt, puis `revealBid(id, amount, salt)` après la phase de commit ; remboursement des perdants en pull. Documenter les limites résiduelles (ex. offres non révélées, dépôt qui trahit un ordre de grandeur).
- Test Forge : simuler l'ordre des transactions (`vm.prank`, `vm.txGasPrice`).
- **Démo live sur Anvil** : `cast rpc evm_setAutomine false`, la victime envoie une offre, un script bot lit `txpool_content`, renvoie une offre plus haute avec un `--priority-gas-price` supérieur, puis `cast rpc evm_mine`.
- **Pipeline mystery vault** (défi du jury : le jury choisit un contrat caché, on doit le détecter, l'exploiter et le corriger en direct) :
  - `script/mystery/DeployMystery.s.sol` : déploie un contrat du pool `src/mystery/vulnerable` choisi par le jury, financé par des comptes victimes ;
  - `pipeline/detect.sh` : Slither + vérifications simples (tx.origin, `ecrecover` sans nonce, appel externe avant mise à jour d'état) ; identification par comparaison du bytecode (`cast code`) avec les artefacts connus si seule l'adresse est fournie ;
  - `pipeline/exploit.sh` : lance le script d'attaque correspondant (réutilise `script/attacks/`) ;
  - `pipeline/patch.sh` : déploie la version de `src/mystery/patched`, relance l'exploit (qui doit échouer) et les tests.

### Tâches communes (à la fin, à 4)
- README : présentation, installation, commandes, tableau d'avancement.
- `docs/reproduction.md` : comment reproduire chaque démo.
- Rapport d'audit final (assemblage des `finding.md`).
- Frontend minimal (optionnel).
- Préparation de la soutenance : chacun présente ses propres failles.

## 7. Démonstration finale attendue (cahier des charges)

Pour chaque faille : déployer le contrat vulnérable sur Anvil, exécuter le test qui reproduit la faille, expliquer cause et
impact, appliquer la correction, relancer les tests pour montrer que l'exploitation ne fonctionne plus, présenter les résultats
Slither et les limites de la solution.

## 8. Barème (/20) – à garder en tête
Compréhension EVM 2 · Qualité des contrats vulnérables 3 · Démonstration contrôlée des vulnérabilités 5 ·
Audit et causes 3 · Corrections et défenses 4 · Tests automatisés et soutenance 3.

## 9. Consignes pour l'agent IA
- Travaille uniquement sur la partie du membre qui t'utilise, sauf demande explicite.
- Ne modifie pas `AuctionBase` sans accord du groupe (c'est une dépendance commune).
- Les failles doivent être **réalistes et minimales** : une faille = une erreur précise et identifiable, pas de code obscur.
- Chaque correctif doit utiliser le mécanisme standard (CEI, ReentrancyGuard, AccessControl, EIP-712 + nonce, commit-reveal, pull payment) et être expliqué.
- Vérifie toujours avec `forge build`, `forge test -vvv` et `forge fmt --check` avant de proposer un commit.
- Ne pousse rien et n'ouvre pas de PR sans l'accord du membre.
