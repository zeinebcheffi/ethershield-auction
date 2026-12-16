// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {Test} from "forge-std/Test.sol";
import {AdminAuctionSecure} from "../../../src/auction/patched/AdminAuctionSecure.sol";
import {ReentrancyAttacker, IAdminAuction} from "../../../src/attackers/ReentrancyAttacker.sol";

contract ReentrancyFixedTest is Test {
    AdminAuctionSecure auction;
    address seller = makeAddr("seller");
    address honest = makeAddr("honest");
    address attackerOwner = makeAddr("attackerOwner");

    function setUp() public {
        auction = new AdminAuctionSecure();
        vm.prank(seller);
        auction.createAuction("Tableau", 0, 1 days);
    }

    // La meme attaque est maintenant bloquee : elle revert, rien n'est vole.
    function test_Fixed_ReentrancyBlocked() public {
        vm.deal(attackerOwner, 1 ether);
        vm.startPrank(attackerOwner);
        ReentrancyAttacker attacker = new ReentrancyAttacker(IAdminAuction(address(auction)));
        attacker.placeBid{value: 1 ether}(0);
        vm.stopPrank();

        vm.deal(honest, 2 ether);
        vm.prank(honest);
        auction.bid{value: 2 ether}(0);

        assertEq(address(auction).balance, 3 ether);

        // L'attaque echoue : le rappel de withdraw() est bloque par nonReentrant
        vm.prank(attackerOwner);
        vm.expectRevert();
        attacker.attack();

        // Les fonds sont intacts, rien n'a ete vole
        assertEq(address(auction).balance, 3 ether);
        assertEq(address(attacker).balance, 0);
    }

    // Non-regression : un utilisateur honnete retire normalement.
    function test_Fixed_NormalWithdrawWorks() public {
        address alice = makeAddr("alice");
        address bob = makeAddr("bob");
        vm.deal(alice, 1 ether);
        vm.deal(bob, 2 ether);

        vm.prank(alice);
        auction.bid{value: 1 ether}(0);
        vm.prank(bob);
        auction.bid{value: 2 ether}(0); // alice est creditee de 1 ETH

        uint256 avant = alice.balance;
        vm.prank(alice);
        auction.withdraw();

        assertEq(alice.balance, avant + 1 ether);
        assertEq(auction.pendingReturns(alice), 0);
    }
}
