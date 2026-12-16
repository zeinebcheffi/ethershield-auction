// SPDX-License-Identifier: MIT
pragma solidity 0.8.24;

import {Test} from "forge-std/Test.sol";
import {AdminAuctionSecure} from "../../../src/auction/patched/AdminAuctionSecure.sol";

/// @notice Pilote des actions aleatoires sur AdminAuctionSecure pour les tests d'invariants.
contract Handler is Test {
    AdminAuctionSecure public auction;
    address[] public actors;
    uint256 public currentId;
    bool public hasAuction;

    constructor(AdminAuctionSecure _auction) {
        auction = _auction;
        for (uint256 i = 0; i < 4; i++) {
            address a = makeAddr(string(abi.encodePacked("actor", vm.toString(i))));
            vm.deal(a, 100 ether);
            actors.push(a);
        }
    }

    function actorsLength() external view returns (uint256) {
        return actors.length;
    }

    function _pick(uint256 seed) internal view returns (address) {
        return actors[seed % actors.length];
    }

    function createAuction(uint256 seed) public {
        vm.prank(_pick(seed));
        currentId = auction.createAuction("objet", 0, 1 days);
        hasAuction = true;
    }

    function bid(uint256 seed, uint256 amount) public {
        if (!hasAuction) return;
        (,,,,, uint256 highestBid, bool ended, bool cancelled) = auction.auctions(currentId);
        if (ended || cancelled) return;

        address a = _pick(seed);
        amount = bound(amount, highestBid + 1, highestBid + 10 ether);
        if (a.balance < amount) return;

        vm.prank(a);
        auction.bid{value: amount}(currentId);
    }

    function withdraw(uint256 seed) public {
        address a = _pick(seed);
        if (auction.pendingReturns(a) == 0) return;
        vm.prank(a);
        auction.withdraw();
    }

    function setFee(uint256 fee) public {
        // le handler a recu ADMIN_ROLE : il teste le plafond avec des valeurs aleatoires
        auction.setFee(fee); // revert tolere si fee > plafond
    }
}
