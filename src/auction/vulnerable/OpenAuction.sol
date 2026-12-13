// SPDX-License-Identifier: MIT
pragma solidity 0.8.24;

import {AuctionBase} from "../AuctionBase.sol";

/// @dev VOLONTAIREMENT VULNÉRABLE : usage pédagogique uniquement.
/// @notice Enchère ouverte : le montant de chaque offre est visible dans le mempool
/// avant d'être incluse dans un bloc. Un attaquant peut donc copier l'offre et
/// surenchérir avec un gas price plus élevé pour passer devant (front-running).
contract OpenAuction is AuctionBase {
    // FAILLE : le montant de bid() est en clair dans la transaction. Le contrat
    // ne fait rien pour le masquer. La faille est dans le réseau (mempool public),
    // la preuve se fait dans les tests et le script d'attaque.

    /// @dev Clôture l'enchère une fois endTime atteint et paie le vendeur
    /// si l'offre gagnante atteint le prix de réserve.
    function endAuction(uint256 id) public override {
        Auction storage a = auctions[id];
        require(!a.ended && !a.cancelled, "Enchere terminee");
        require(block.timestamp >= a.endTime, "Enchere encore active");

        a.ended = true;

        if (a.highestBidder != address(0) && a.highestBid >= a.reservePrice) {
            (bool ok,) = payable(a.seller).call{value: a.highestBid}("");
            require(ok, "Paiement vendeur echoue");
        }
    }

    /// @dev Annulation par le vendeur tant que l'enchère n'est pas terminée.
    function cancelAuction(uint256 id) public override {
        Auction storage a = auctions[id];
        require(msg.sender == a.seller, "Seul le vendeur peut annuler");
        require(!a.ended && !a.cancelled, "Enchere terminee");

        a.cancelled = true;

        if (a.highestBidder != address(0)) {
            _refundPreviousBidder(a.highestBidder, a.highestBid);
        }
    }

    /// @dev Remboursement par envoi direct de l'ETH (push payment).
    function _refundPreviousBidder(address bidder, uint256 amount) internal override {
        (bool ok,) = payable(bidder).call{value: amount}("");
        require(ok, "Remboursement echoue");
    }
}
