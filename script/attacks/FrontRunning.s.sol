// SPDX-License-Identifier: MIT
pragma solidity 0.8.24;

import {Script, console} from "forge-std/Script.sol";
import {OpenAuction} from "../../src/auction/vulnerable/OpenAuction.sol";

/// @dev Attaque front-running sur OpenAuction, exécutée sur Anvil.
/// Clés publiques par défaut d'Anvil : à n'utiliser QUE en local.
contract FrontRunningAttack is Script {
    uint256 constant ALICE_PK = 0xac0974bec39a17e36ba4a6b4d238ff944bacb478cbed5efcae784d7bf4f2ff80; // vendeuse
    uint256 constant BOB_PK = 0x59c6995e998f97a5a0044966f0945389dc9e86dae88c7a8412f4603b6b78690d; // victime
    uint256 constant EVE_PK = 0x5de4111afa1a4b94908f83103eb1f1706367c2e68ca870fc3fb9a804cdab365a; // attaquante

    function run() external {
        // 1. Alice déploie le contrat et crée une enchère
        vm.startBroadcast(ALICE_PK);
        OpenAuction auction = new OpenAuction();
        uint256 id = auction.createAuction("Tableau", 1 ether, 1 hours);
        vm.stopBroadcast();

        // 2. Bob fait une offre de 1 ETH
        vm.startBroadcast(BOB_PK);
        auction.bid{value: 1 ether}(id);
        vm.stopBroadcast();

        // 3. Eve surenchérit à 1,1 ETH
        vm.startBroadcast(EVE_PK);
        auction.bid{value: 1.1 ether}(id);
        vm.stopBroadcast();

        (,,,, address highestBidder, uint256 highestBid,,) = auction.auctions(id);
        console.log("Contrat:", address(auction));
        console.log("Meilleur encherisseur (Eve attendue):", highestBidder);
        console.log("Offre gagnante (wei):", highestBid);
    }
}
