// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {ReentrancyGuard} from "@openzeppelin/contracts/utils/ReentrancyGuard.sol";
import {AuctionBase} from "../AuctionBase.sol";

/// @notice Version corrigee d'AdminAuction (correctif reentrancy).
contract AdminAuctionSecure is AuctionBase, ReentrancyGuard {
    mapping(address => uint256) public pendingReturns;

    function _refundPreviousBidder(address bidder, uint256 amount) internal override {
        pendingReturns[bidder] += amount;
    }

    // CORRECTIF : Checks-Effects-Interactions + nonReentrant
    function withdraw() external nonReentrant {
        uint256 amount = pendingReturns[msg.sender]; // Checks
        require(amount > 0, "Rien a retirer");

        pendingReturns[msg.sender] = 0; // Effects : remise a zero AVANT l'envoi

        (bool ok,) = msg.sender.call{value: amount}(""); // Interactions
        require(ok, "Transfert echoue");
        emit Withdrawn(msg.sender, amount);
    }

    // Coquilles vides pour l'instant (access control a l'etape 2).
    function endAuction(uint256 id) public override {}
    function cancelAuction(uint256 id) public override {}
}