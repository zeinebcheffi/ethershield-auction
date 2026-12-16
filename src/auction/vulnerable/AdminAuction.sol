// SPDX-License-Identifier: MIT
pragma solidity 0.8.24;

import {AuctionBase} from "../AuctionBase.sol";

/// @dev VOLONTAIREMENT VULNÉRABLE : usage pédagogique uniquement.
///      Faille 1 : reentrancy sur withdraw().
///      Faille 2 : access control absent sur endAuction(), setFee(), setFeeRecipient().
contract AdminAuction is AuctionBase {
    uint256 public constant BPS = 10_000;

    address public admin;
    address public feeRecipient;
    uint256 public feeBps = 250; // 2,5 %

    mapping(address => uint256) public pendingReturns;

    event FeeUpdated(uint256 oldFeeBps, uint256 newFeeBps);
    event FeeRecipientUpdated(address oldRecipient, address newRecipient);

    constructor() {
        admin = msg.sender;
        feeRecipient = msg.sender;
    }

    function _refundPreviousBidder(address bidder, uint256 amount) internal override {
        pendingReturns[bidder] += amount;
    }

    // FAILLE (access control) : aucune verification de l'appelant ni de endTime.
    // N'importe qui peut cloturer l'enchere a tout moment (ex : des qu'il est en tete).
    function endAuction(uint256 id) public override {
        Auction storage a = auctions[id];
        require(a.seller != address(0), "Enchere inexistante");
        require(!a.ended && !a.cancelled, "Enchere close");

        a.ended = true;
        _settle(a);
        emit AuctionEnded(id, a.highestBidder, a.highestBid);
    }

    function cancelAuction(uint256 id) public override {
        Auction storage a = auctions[id];
        require(msg.sender == a.seller, "Reserve au vendeur");
        require(!a.ended && !a.cancelled, "Enchere close");

        a.cancelled = true;
        if (a.highestBidder != address(0)) {
            pendingReturns[a.highestBidder] += a.highestBid;
        }
        emit AuctionCancelled(id);
    }

    // FAILLE (access control) : n'importe qui peut fixer les frais, jusqu'a 100 %.
    function setFee(uint256 newFeeBps) external {
        emit FeeUpdated(feeBps, newFeeBps);
        feeBps = newFeeBps;
    }

    // FAILLE (access control) : n'importe qui peut detourner les frais vers son adresse.
    function setFeeRecipient(address newRecipient) external {
        emit FeeRecipientUpdated(feeRecipient, newRecipient);
        feeRecipient = newRecipient;
    }

    // FAILLE (reentrancy) : l'ETH est envoye AVANT la remise a zero du solde.
    function withdraw() external {
        uint256 amount = pendingReturns[msg.sender];
        require(amount > 0, "Rien a retirer");

        (bool ok,) = msg.sender.call{value: amount}(""); // FAILLE : appel externe avant la mise a jour
        require(ok, "Transfert echoue");

        pendingReturns[msg.sender] = 0;
        emit Withdrawn(msg.sender, amount);
    }

    // Repartit le prix final : vendeur + frais, ou remboursement si la reserve n'est pas atteinte.
    function _settle(Auction storage a) internal {
        if (a.highestBidder == address(0)) return;

        if (a.highestBid >= a.reservePrice) {
            uint256 fee = (a.highestBid * feeBps) / BPS;
            pendingReturns[a.seller] += a.highestBid - fee;
            pendingReturns[feeRecipient] += fee;
        } else {
            pendingReturns[a.highestBidder] += a.highestBid;
        }
    }
}
