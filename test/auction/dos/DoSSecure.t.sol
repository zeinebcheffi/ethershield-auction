// SPDX-License-Identifier: MIT
pragma solidity 0.8.24;

import {Test} from "forge-std/Test.sol";
import {DoSAuctionSecure} from "../../../src/auction/patched/DoSAuctionSecure.sol";
import {RejectingBidderSecure} from "../../../src/attackers/RejectingBidderSecure.sol";

contract DoSSecureTest is Test {
    DoSAuctionSecure public auction;
    RejectingBidderSecure public attacker;

    address public seller;
    address public honestBidder;

    uint256 public auctionId;

    function setUp() public {
        seller = makeAddr("seller");
        honestBidder = makeAddr("honestBidder");

        auction = new DoSAuctionSecure();
        attacker = new RejectingBidderSecure(auction);

        vm.prank(seller);
        auctionId = auction.createAuction("Ordinateur portable", 0.1 ether, 1 days);
    }

    function test_Fix_DoS() public {
        // L'attaquant place une premiere enchere.
        vm.deal(address(attacker), 2 ether);
        attacker.placeBid{value: 1 ether}(auctionId);

        // L'utilisateur honnete dispose de 2 ETH.
        vm.deal(honestBidder, 2 ether);

        // La surenchere doit reussir malgre le refus de paiement de l'attaquant.
        vm.prank(honestBidder);
        auction.bid{value: 2 ether}(auctionId);

        // L'utilisateur honnete devient le meilleur encherisseur.
        (,,,, address highestBidder, uint256 highestBid,,) = auction.auctions(auctionId);

        assertEq(highestBidder, honestBidder);
        assertEq(highestBid, 2 ether);

        // Le remboursement de l'attaquant est enregistre, sans transfert automatique.
        assertEq(auction.pendingReturns(address(attacker)), 1 ether);
    }

    function test_WithdrawRefund() public {
        address firstBidder = makeAddr("firstBidder");

        // Le premier enchérisseur place une offre de 1 ETH.
        vm.deal(firstBidder, 2 ether);
        vm.prank(firstBidder);
        auction.bid{value: 1 ether}(auctionId);

        // Le deuxième enchérisseur surenchérit avec 2 ETH.
        vm.deal(honestBidder, 2 ether);
        vm.prank(honestBidder);
        auction.bid{value: 2 ether}(auctionId);

        // Vérifier que le remboursement est disponible.
        assertEq(auction.pendingReturns(firstBidder), 1 ether);

        // Le premier enchérisseur retire son remboursement.
        vm.prank(firstBidder);
        auction.withdraw();

        // Vérifier que le remboursement a bien été effectué.
        assertEq(auction.pendingReturns(firstBidder), 0);
        assertEq(firstBidder.balance, 2 ether);
    }

    function test_WithdrawSellerProceeds() public {
        // Un utilisateur place une enchere de 2 ETH.
        vm.deal(honestBidder, 2 ether);
        vm.prank(honestBidder);
        auction.bid{value: 2 ether}(auctionId);

        // Avancer le temps jusqu'a l'expiration de l'enchere.
        vm.warp(block.timestamp + 1 days);

        // Le vendeur termine l'enchere.
        vm.prank(seller);
        auction.endAuction(auctionId);

        // Verifier que les gains sont disponibles.
        assertEq(auction.pendingSellerProceeds(seller), 2 ether);

        // Le vendeur retire ses gains.
        vm.prank(seller);
        auction.withdrawSellerProceeds();

        // Verifier le transfert.
        assertEq(auction.pendingSellerProceeds(seller), 0);
        assertEq(seller.balance, 2 ether);
    }
}
