// SPDX-License-Identifier: MIT
pragma solidity 0.8.24;

import {Test} from "forge-std/Test.sol";
import {AdminAuctionSecure} from "../../../src/auction/patched/AdminAuctionSecure.sol";
import {AuctionHijacker, IAuctionAdmin} from "../../../src/attackers/AuctionHijacker.sol";

contract AccessControlFixedTest is Test {
    AdminAuctionSecure auction;
    address seller = makeAddr("seller");
    address honest = makeAddr("honest");
    address attackerOwner = makeAddr("attackerOwner");

    function setUp() public {
        // Le contrat de test (address(this)) deploie -> il est admin.
        auction = new AdminAuctionSecure();
        vm.prank(seller);
        auction.createAuction("Tableau", 1 ether, 1 days);
    }

    // Le detournement des frais echoue : setFeeRecipient est reserve a ADMIN_ROLE.
    function test_Fixed_StealFeesBlocked() public {
        vm.prank(attackerOwner);
        AuctionHijacker hijacker = new AuctionHijacker(IAuctionAdmin(address(auction)));

        vm.prank(attackerOwner);
        vm.expectRevert(); // AccessControlUnauthorizedAccount
        hijacker.stealFees();
    }

    // La cloture par un tiers, ou avant endTime, echoue.
    function test_Fixed_AnyoneEndsEarlyBlocked() public {
        vm.deal(attackerOwner, 1 ether);
        vm.prank(attackerOwner);
        auction.bid{value: 1 ether}(0);

        // Un tiers ne peut pas cloturer
        vm.prank(attackerOwner);
        vm.expectRevert("Non autorise");
        auction.endAuction(0);

        // Meme le vendeur ne peut pas cloturer avant endTime
        vm.prank(seller);
        vm.expectRevert("Enchere en cours");
        auction.endAuction(0);
    }

    // Non-regression : le vendeur cloture apres endTime, frais au taux normal.
    function test_Fixed_NormalSettlement() public {
        vm.deal(honest, 10 ether);
        vm.prank(honest);
        auction.bid{value: 10 ether}(0);

        vm.warp(block.timestamp + 1 days + 1); // apres endTime
        vm.prank(seller);
        auction.endAuction(0);

        // frais 2,5 % = 0,25 ETH, le vendeur touche 9,75 ETH
        assertEq(auction.pendingReturns(seller), 9.75 ether);
    }

    // Le plafond de frais est respecte : meme l'admin ne depasse pas 10 %.
    function test_Fixed_FeeCapEnforced() public {
        vm.expectRevert("Frais trop eleves");
        auction.setFee(10_000);
    }
}
