// SPDX-License-Identifier: MIT
pragma solidity 0.8.24;

import {Test} from "forge-std/Test.sol";
import {OpenAuction} from "../../../src/auction/vulnerable/OpenAuction.sol";
import {SealedAuction} from "../../../src/auction/patched/SealedAuction.sol";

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
        vm.prank(alice);
        uint256 id = auction.createAuction("Tableau", 1 ether, 1 hours);

        vm.prank(bob);
        auction.bid{value: 1 ether}(id);

        vm.prank(eve);
        auction.bid{value: 1.1 ether}(id);

        (,,,, address highestBidder, uint256 highestBid,,) = auction.auctions(id);
        assertEq(highestBidder, eve);
        assertEq(highestBid, 1.1 ether);

        assertEq(auction.pendingReturns(bob), 1 ether);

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

        vm.warp(block.timestamp + 1 hours + 1);
        auction.endAuction(id);

        assertEq(auction.pendingReturns(alice), 2 ether);
        assertEq(auction.pendingReturns(bob), 1 ether);

        uint256 bobBalanceBefore = bob.balance;
        vm.prank(bob);
        auction.withdraw();
        assertEq(bob.balance, bobBalanceBefore + 1 ether);
        assertEq(auction.pendingReturns(bob), 0);
    }
}

/// @dev Tests de la version corrigée SealedAuction (commit-reveal).
contract FrontRunningFixedTest is Test {
    SealedAuction internal auction;

    address internal alice = makeAddr("alice");
    address internal bob = makeAddr("bob");
    address internal eve = makeAddr("eve");

    function setUp() public {
        auction = new SealedAuction();
        vm.deal(alice, 10 ether);
        vm.deal(bob, 10 ether);
        vm.deal(eve, 10 ether);
    }

    /// @notice Eve copie l'engagement de Bob et tente de le révéler depuis son compte.
    function test_Fixed_FrontRunning() public {
        vm.prank(alice);
        uint256 id = auction.createAuction("Tableau", 1 ether, 1 hours);

        bytes32 salt = keccak256("secret-bob");
        uint256 bobAmount = 1.5 ether;
        bytes32 bobHash = keccak256(abi.encode(id, bob, bobAmount, salt));

        // Phase de commit : Bob envoie son engagement
        vm.prank(bob);
        auction.commitBid{value: 1.5 ether}(id, bobHash);

        // Eve copie le même engagement et le soumet depuis son compte
        vm.prank(eve);
        auction.commitBid{value: 1.5 ether}(id, bobHash);

        // Passage en phase de reveal
        vm.warp(block.timestamp + 1 hours);

        // Bob révèle légitimement son offre
        vm.prank(bob);
        auction.revealBid(id, bobAmount, salt);

        // Eve reprend le montant et le salt de Bob : le hash ne correspond pas
        vm.prank(eve);
        vm.expectRevert("Commitment invalide");
        auction.revealBid(id, bobAmount, salt);

        // Bob reste le meilleur enchérisseur
        (,,,, address highestBidder, uint256 highestBid,,) = auction.auctions(id);
        assertEq(highestBidder, bob);
        assertEq(highestBid, bobAmount);
    }
}
