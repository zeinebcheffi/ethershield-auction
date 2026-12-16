// SPDX-License-Identifier: MIT
pragma solidity 0.8.24;

import {Test} from "forge-std/Test.sol";
import {AdminAuctionSecure} from "../../../src/auction/patched/AdminAuctionSecure.sol";
import {Handler} from "./Handler.sol";

contract AdminAuctionInvariantTest is Test {
    AdminAuctionSecure auction;
    Handler handler;

    function setUp() public {
        auction = new AdminAuctionSecure(); // address(this) = admin + feeRecipient
        handler = new Handler(auction);
        auction.grantRole(auction.ADMIN_ROLE(), address(handler));
        targetContract(address(handler));
    }

    // Le contrat detient toujours au moins ce qu'il doit a tout le monde.
    function invariant_Solvency() public view {
        uint256 owed = auction.pendingReturns(address(this)); // feeRecipient
        for (uint256 i = 0; i < handler.actorsLength(); i++) {
            owed += auction.pendingReturns(handler.actors(i));
        }
        assertGe(address(auction).balance, owed);
    }

    // Les frais ne depassent jamais le plafond, quelle que soit la sequence d'appels.
    function invariant_FeeCap() public view {
        assertLe(auction.feeBps(), auction.MAX_FEE_BPS());
    }
}
