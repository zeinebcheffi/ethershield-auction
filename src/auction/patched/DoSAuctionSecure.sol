// SPDX-License-Identifier: MIT
pragma solidity 0.8.24;

import {AuctionBase} from "../AuctionBase.sol";
import {ReentrancyGuard} from "@openzeppelin/contracts/utils/ReentrancyGuard.sol";

/// @title DoSAuctionSecure
/// @author Zeineb Chehidi
/// @notice Version securisee de l'enchere contre les attaques DoS.
/// @dev Utilise Pull Payment pour eviter les remboursements automatiques.
contract DoSAuctionSecure is AuctionBase, ReentrancyGuard {
    // Montants que chaque encherisseur peut retirer.
    mapping(address => uint256) public pendingReturns;
    mapping(address => uint256) public pendingSellerProceeds;

    /// @notice Place une enchere sans rembourser automatiquement l'ancien encherisseur.
    /// @dev Le remboursement est enregistre pour un retrait ulterieur.
    function bid(uint256 id) public payable override {
        Auction storage a = auctions[id];

        require(a.seller != address(0), "Enchere inexistante");
        require(!a.ended && !a.cancelled, "Enchere close");
        require(block.timestamp < a.endTime, "Enchere expiree");
        require(msg.value > a.highestBid, "Offre trop basse");

        address previousBidder = a.highestBidder;
        uint256 previousBid = a.highestBid;

        if (previousBidder != address(0)) {
            pendingReturns[previousBidder] += previousBid;
        }

        a.highestBidder = msg.sender;
        a.highestBid = msg.value;

        emit BidPlaced(id, msg.sender, msg.value);
    }

    /// @notice Permet a un encherisseur de retirer son remboursement.
    /// @dev CEI + nonReentrant pour proteger le retrait.
    function withdraw() external nonReentrant {
        uint256 amount = pendingReturns[msg.sender];

        require(amount > 0, "Aucun montant a retirer");

        // Checks-Effects-Interactions : mise a zero avant le transfert.
        pendingReturns[msg.sender] = 0;

        (bool success,) = payable(msg.sender).call{value: amount}("");

        require(success, "Retrait echoue");

        emit Withdrawn(msg.sender, amount);
    }

    /// @notice Termine une enchere apres son expiration.
    function endAuction(uint256 id) public override {
        Auction storage a = auctions[id];

        require(a.seller != address(0), "Enchere inexistante");
        require(!a.ended && !a.cancelled, "Enchere deja fermee");
        require(msg.sender == a.seller, "Seul le vendeur");
        require(block.timestamp >= a.endTime, "Enchere non expiree");

        a.ended = true;

        if (a.highestBidder != address(0) && a.highestBid >= a.reservePrice) {
            pendingSellerProceeds[a.seller] += a.highestBid;

            emit AuctionEnded(id, a.highestBidder, a.highestBid);
        } else {
            if (a.highestBidder != address(0)) {
                pendingReturns[a.highestBidder] += a.highestBid;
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

        // Le remboursement est enregistre pour un retrait ulterieur.
        if (a.highestBidder != address(0)) {
            pendingReturns[a.highestBidder] += a.highestBid;
        }

        emit AuctionCancelled(id);
    }

    /// @notice Permet au vendeur de retirer ses gains.
    function withdrawSellerProceeds() external nonReentrant {
        uint256 amount = pendingSellerProceeds[msg.sender];

        require(amount > 0, "Aucun montant a retirer");

        // Mise a zero avant le transfert.
        pendingSellerProceeds[msg.sender] = 0;

        (bool success,) = payable(msg.sender).call{value: amount}("");

        require(success, "Retrait echoue");

        emit Withdrawn(msg.sender, amount);
    }

    /// @notice Enregistre le remboursement sans transfert automatique.
    /// @dev Evite qu'un encherisseur bloque les autres par un refus de paiement.
    function _refundPreviousBidder(address bidder, uint256 amount) internal override {
        pendingReturns[bidder] += amount;
    }
}
