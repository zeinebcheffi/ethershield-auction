// SPDX-License-Identifier: MIT
pragma solidity 0.8.24;

import {Test} from "forge-std/Test.sol";
import {OpenAuction} from "../../../src/auction/vulnerable/OpenAuction.sol";

/// @dev Tests de la faille front-running sur OpenAuction (version vulnérable).
contract FrontRunningTest is Test {
    OpenAuction internal auction;

    address internal alice = makeAddr("alice"); // vendeur
    address internal bob = makeAddr("bob"); // victime
    address internal eve = makeAddr("eve"); // attaquante

    function setUp() public {
        auction = new OpenAuction();
        vm.deal(alice, 10 ether);
        vm.deal(bob, 10 ether);
        vm.deal(eve, 10 ether);
    }

    /// @notice Eve voit l'offre de Bob, surenchérit juste après, et Bob est refusé.
    function test_Exploit_FrontRunning() public {
        // Alice met un objet en vente, réserve 1 ETH, durée 1 heure
        vm.prank(alice);
        uint256 id = auction.createAuction("Tableau", 1 ether, 1 hours);

        // Bob envoie son offre de 1 ETH (visible dans le mempool sur un vrai réseau)
        vm.prank(bob);
        auction.bid{value: 1 ether}(id);

        // Eve lit l'offre de Bob et envoie 1,1 ETH juste après (front-running)
        vm.prank(eve);
        auction.bid{value: 1.1 ether}(id);

        // Eve est devenue le meilleur enchérisseur
        (,,,, address highestBidder, uint256 highestBid,,) = auction.auctions(id);
        assertEq(highestBidder, eve);
        assertEq(highestBid, 1.1 ether);

        // Bob voit son ancienne offre remboursée sur pendingReturns
        assertEq(auction.pendingReturns(bob), 1 ether);

        // L'offre de Bob, si elle est incluse après, est refusée
        vm.prank(bob);
        vm.expectRevert("Offre trop basse");
        auction.bid{value: 1 ether}(id);
    }

    /// @notice Non-régression : une enchère normale se termine et les fonds sont restitués.
    function test_Normal_OpenAuction() public {
        vm.prank(alice);
        uint256 id = auction.createAuction("Montre", 1 ether, 1 hours);

        vm.prank(bob);
        auction.bid{value: 1 ether}(id);

        vm.prank(eve);
        auction.bid{value: 2 ether}(id);

        // Après la fin de l'enchère
        vm.warp(block.timestamp + 1 hours + 1);
        auction.endAuction(id);

        // Alice reçoit 2 ETH (offre gagnante), Bob récupère son 1 ETH
        assertEq(auction.pendingReturns(alice), 2 ether);
        assertEq(auction.pendingReturns(bob), 1 ether);

        uint256 bobBalanceBefore = bob.balance;
        vm.prank(bob);
        auction.withdraw();
        assertEq(bob.balance, bobBalanceBefore + 1 ether);
        assertEq(auction.pendingReturns(bob), 0);
    }
}
