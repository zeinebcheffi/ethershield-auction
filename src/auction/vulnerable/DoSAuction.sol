// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {AuctionBase} from "../AuctionBase.sol";

/// @title DoSAuction
/// @author Zeineb Chehidi
/// @notice Enchere avec une vulnerabilite Denial of Service (DoS).
/// @dev VOLONTAIREMENT VULNERABLE : usage pedagogique uniquement.
contract DoSAuction is AuctionBase {
    // Montants dus aux vendeurs apres la cloture des encheres.
    mapping(address => uint256) public pendingSellerProceeds;

    /// @notice Termine une enchere apres son expiration.
    /// @dev Le vendeur peut uniquement terminer sa propre enchere.
    function endAuction(uint256 id) public override {
        Auction storage a = auctions[id];

        require(a.seller != address(0), "Enchere inexistante");
        require(!a.ended && !a.cancelled, "Enchere deja fermee");
        require(msg.sender == a.seller, "Seul le vendeur");
        require(block.timestamp >= a.endTime, "Enchere non expiree");

        a.ended = true;

        // Le vendeur recoit le montant si le prix de reserve est atteint.
        if (a.highestBidder != address(0) && a.highestBid >= a.reservePrice) {
            pendingSellerProceeds[a.seller] += a.highestBid;

            emit AuctionEnded(id, a.highestBidder, a.highestBid);
        } else {
            // Si le prix de reserve n'est pas atteint, l'offre est remboursee.
            if (a.highestBidder != address(0)) {
                _refundPreviousBidder(a.highestBidder, a.highestBid);
            }

            emit AuctionEnded(id, address(0), 0);
        }
    }

    /// @notice Annule une enchere avant sa date d'expiration.
    function cancelAuction(uint256 id) public override {
        Auction storage a = auctions[id];

        require(a.seller != address(0), "Enchere inexistante");
        require(!a.ended && !a.cancelled, "Enchere deja fermee");
        require(msg.sender == a.seller, "Seul le vendeur");
        require(block.timestamp < a.endTime, "Enchere expiree");

        a.cancelled = true;

        // Remboursement du meilleur enchérisseur.
        if (a.highestBidder != address(0)) {
            _refundPreviousBidder(a.highestBidder, a.highestBid);
        }

        emit AuctionCancelled(id);
    }

    /// @notice Retire le produit d'une vente.
    /// @dev Le vendeur retire ses fonds apres la cloture.
    function withdrawSellerProceeds() external {
        uint256 amount = pendingSellerProceeds[msg.sender];

        require(amount > 0, "Aucun montant a retirer");

        // Mise a jour de l'etat avant l'appel externe.
        pendingSellerProceeds[msg.sender] = 0;

        (bool success,) = payable(msg.sender).call{value: amount}("");

        require(success, "Retrait echoue");

        emit Withdrawn(msg.sender, amount);
    }

    /// @notice Rembourse directement l'ancien meilleur encherisseur.
    /// @dev VOLONTAIREMENT VULNERABLE : remboursement push avec require(ok).
    function _refundPreviousBidder(address bidder, uint256 amount) internal override {
        // FAILLE : si le destinataire refuse l'ETH, toute la transaction echoue.
        (bool success,) = payable(bidder).call{value: amount}("");

        require(success, "Remboursement echoue");
    }
}
